pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Greetd
import Quickshell.Services.UPower
import Quickshell.Services.Pipewire

ShellRoot {
    id: root

    readonly property string passwordlessUser: "arcade"
    readonly property string fallbackWallpaper: "file:///usr/share/wallpapers/Arcade/contents/images/3840x2160.png"
    readonly property string arcadeLogoPrimary: "file:///usr/share/calamares/branding/arcade/logo.png"
    readonly property string arcadeLogoSecondary: "file:///usr/share/calamares/branding/arcade/arcade-logo.png"
    readonly property var unsplashWallpapers: [
        { url: "https://images.unsplash.com/photo-1506744038136-46273834b3fb?auto=format&fit=crop&w=2560&q=85", credit: "Photo by Bailey Zindel on Unsplash" },
        { url: "https://images.unsplash.com/photo-1470071459604-3b5ec3a7fe05?auto=format&fit=crop&w=2560&q=85", credit: "Photo by v2osk on Unsplash" },
        { url: "https://images.unsplash.com/photo-1441974231531-c6227db76b6e?auto=format&fit=crop&w=2560&q=85", credit: "Photo by Sebastian Unrau on Unsplash" },
        { url: "https://images.unsplash.com/photo-1511497584788-876760111969?auto=format&fit=crop&w=2560&q=85", credit: "Photo by Casey Horner on Unsplash" },
        { url: "https://images.unsplash.com/photo-1464822759023-fed622ff2c3b?auto=format&fit=crop&w=2560&q=85", credit: "Photo by Kalen Emsley on Unsplash" },
        { url: "https://images.unsplash.com/photo-1501785888041-af3ef285b470?auto=format&fit=crop&w=2560&q=85", credit: "Photo by Pietro De Grandi on Unsplash" },
        { url: "https://images.unsplash.com/photo-1472214103451-9374bd1c798e?auto=format&fit=crop&w=2560&q=85", credit: "Photo by Robert Lukeman on Unsplash" },
        { url: "https://images.unsplash.com/photo-1433086966358-54859d0ed716?auto=format&fit=crop&w=2560&q=85", credit: "Photo by Blake Verdoorn on Unsplash" }
    ]
    readonly property int pickedWallpaperIdx: Math.floor(Math.random() * unsplashWallpapers.length)
    property string activeWallpaper: unsplashWallpapers[pickedWallpaperIdx].url
    property string activeCredit: unsplashWallpapers[pickedWallpaperIdx].credit

    readonly property string uiFont: {
        const installed = Qt.fontFamilies();
        for (const f of ["SF Pro Display", "SF Pro Rounded", "Inter", "Plus Jakarta Sans", "Noto Sans"]) {
            if (installed.indexOf(f) >= 0)
                return f;
        }
        return "sans-serif";
    }

    property var availableUsers: ["arcade"]
    property string selectedUser: "arcade"
    property var availableSessions: [{ name: "Arcade Crystal", exec: "arcade-session" }]
    property string selectedSessionName: "Arcade Crystal"
    property string selectedSessionExec: "arcade-session"

    property string errorText: ""
    property bool busy: false
    property bool launching: false
    property string pendingPassword: ""
    property bool unlockOpen: false
    property bool sessionPickerOpen: false
    property bool newSessionMode: false
    property bool showPassword: false
    property bool powerMenuOpen: false

    // Real system status properties
    property bool wifiConnected: false
    property bool ethConnected: false
    property bool btPowered: false

    readonly property bool passwordless: selectedUser.trim() === passwordlessUser
    readonly property bool hasBattery: UPower.displayDevice.ready && UPower.displayDevice.isPresent
    readonly property int batteryPercent: hasBattery ? Math.round(UPower.displayDevice.percentage) : 0

    readonly property PwNode audioSink: Pipewire.defaultAudioSink
    readonly property bool hasAudioSink: audioSink !== null && (audioSink?.ready ?? false)
    readonly property bool audioMuted: audioSink?.audio?.muted ?? false

    PwObjectTracker {
        objects: [root.audioSink]
    }

    signal loginFailed()

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    FileView {
        id: passwdFile
        path: "/etc/passwd"
        onLoaded: {
            const lines = text().split("\n");
            const found = [];
            for (const line of lines) {
                if (!line || line.startsWith("#")) continue;
                const parts = line.split(":");
                if (parts.length < 7) continue;
                const name = parts[0];
                const uid = parseInt(parts[2], 10);
                const shell = parts[6];
                if ((uid >= 1000 && uid < 65534 && !shell.endsWith("nologin") && !shell.endsWith("false")) || name === root.passwordlessUser) {
                    if (found.indexOf(name) < 0)
                        found.push(name);
                }
            }
            if (found.length > 0) {
                root.availableUsers = found;
                if (found.indexOf(root.selectedUser) < 0)
                    root.selectedUser = found[0];
            }
        }
    }

    Process {
        id: sessionsProc
        running: true
        command: ["sh", "-c", "for f in /usr/share/wayland-sessions/*.desktop /usr/share/xsessions/*.desktop; do [ -f \"$f\" ] || continue; name=$(grep -m1 \"^Name=\" \"$f\" | cut -d= -f2-); exec_cmd=$(grep -m1 \"^Exec=\" \"$f\" | cut -d= -f2-); [ -n \"$name\" ] && [ -n \"$exec_cmd\" ] && printf \"%s\\t%s\\n\" \"$name\" \"$exec_cmd\"; done"]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n");
                const list = [];
                for (const line of lines) {
                    const parts = line.split("\t");
                    if (parts.length >= 2 && parts[0].length > 0 && parts[1].length > 0) {
                        list.push({ name: parts[0], exec: parts[1] });
                    }
                }
                if (list.length > 0) {
                    root.availableSessions = list;
                    root.selectedSessionName = list[0].name;
                    root.selectedSessionExec = list[0].exec;
                }
            }
        }
    }

    Process {
        id: statusProc
        command: ["sh", "-c", "wifi=0; for d in /sys/class/net/*; do [ -d \"$d/wireless\" ] && [ \"$(cat \"$d/operstate\" 2>/dev/null)\" = \"up\" ] && wifi=1; done; eth=0; for d in /sys/class/net/*; do [ ! -d \"$d/wireless\" ] && [ \"$(basename \"$d\")\" != \"lo\" ] && [ \"$(cat \"$d/operstate\" 2>/dev/null)\" = \"up\" ] && eth=1; done; bt=0; if [ -d /sys/class/bluetooth ] && ls /sys/class/bluetooth/hci* >/dev/null 2>&1; then if command -v bluetoothctl >/dev/null 2>&1 && bluetoothctl show 2>/dev/null | grep -q \"Powered: yes\"; then bt=1; fi; fi; echo \"$wifi $eth $bt\""]
        stdout: StdioCollector {
            onStreamFinished: {
                const parts = text.trim().split(/\s+/);
                if (parts.length >= 3) {
                    root.wifiConnected = parts[0] === "1";
                    root.ethConnected = parts[1] === "1";
                    root.btPowered = parts[2] === "1";
                }
            }
        }
    }

    Timer {
        running: true
        repeat: true
        triggeredOnStart: true
        interval: 10000
        onTriggered: {
            if (!statusProc.running)
                statusProc.running = true;
        }
    }

    Process {
        id: powerProc
    }

    Timer {
        id: launchTimer
        interval: 340
        onTriggered: Greetd.launch(root.selectedSessionExec.trim().split(/\s+/))
    }

    function showError(text) {
        root.errorText = text;
        root.sessionPickerOpen = false;
        root.unlockOpen = true;
        root.loginFailed();
    }

    function resetAttempt(text) {
        Greetd.cancelSession();
        launchTimer.stop();
        root.busy = false;
        root.launching = false;
        root.pendingPassword = "";
        root.showError(text);
    }

    function submitLogin(password) {
        if (root.busy) return;
        const user = root.selectedUser.trim();
        if (user.length === 0) {
            root.showError("Enter a username");
            return;
        }
        root.errorText = "";
        root.busy = true;
        root.pendingPassword = password;
        Greetd.createSession(user);
    }

    Connections {
        target: Greetd

        function onAuthMessage(message, error, responseRequired, echoResponse) {
            if (error && message && message.length > 0)
                console.warn("greetd:", message);
            if (!responseRequired || !root.busy) return;
            Greetd.respond(root.pendingPassword);
            root.pendingPassword = "";
        }

        function onReadyToLaunch() {
            root.errorText = "";
            root.launching = true;
            launchTimer.restart();
        }

        function onAuthFailure(message) {
            root.resetAttempt("Incorrect password");
        }

        function onError(error) {
            root.resetAttempt("Login failed. Please try again.");
        }
    }

    // Crisp HiDPI SVG icon component (2x supersampled vector)
    component SvgIcon: Image {
        required property string svgPath
        property real iconSize: 20
        property string strokeColor: "#F5FFFFFF"

        width: iconSize
        height: iconSize
        sourceSize: Qt.size(Math.round(iconSize * 2), Math.round(iconSize * 2))
        smooth: true
        antialiasing: true
        fillMode: Image.PreserveAspectFit
        source: "data:image/svg+xml;utf8," + encodeURIComponent(
            "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' fill='none' stroke='" +
            strokeColor +
            "' stroke-width='2' stroke-linecap='round' stroke-linejoin='round'>" +
            svgPath + "</svg>"
        )
    }

    // Balanced dark-tinted frosted glass (high-contrast & visible even over bright white wallpapers)
    component FrostedGlass: Item {
        id: glassRoot
        required property Item rootContainer
        required property string bgSource
        property real glassRadius: 24
        property color tintColor: Qt.rgba(0.08, 0.10, 0.14, 0.36)
        property color borderColor: Qt.rgba(1, 1, 1, 0.34)
        property real blurStrength: 0.56
        property real glassBrightness: -0.06

        readonly property point mappedPos: glassRoot.mapToItem(rootContainer, 0, 0)

        Item {
            id: bgCrop
            anchors.fill: parent
            visible: false
            clip: true
            layer.enabled: true

            Image {
                x: -glassRoot.mappedPos.x
                y: -glassRoot.mappedPos.y
                width: glassRoot.rootContainer.width
                height: glassRoot.rootContainer.height
                source: glassRoot.bgSource
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
            }
        }

        Rectangle {
            id: pillMask
            anchors.fill: parent
            radius: glassRoot.glassRadius
            color: "#FFFFFF"
            visible: false
            layer.enabled: true
        }

        MultiEffect {
            anchors.fill: parent
            source: bgCrop
            autoPaddingEnabled: false
            blurEnabled: true
            blurMax: 44
            blur: glassRoot.blurStrength
            saturation: 0.06
            brightness: glassRoot.glassBrightness
            maskEnabled: true
            maskSource: pillMask
        }

        Rectangle {
            anchors.fill: parent
            radius: glassRoot.glassRadius
            color: glassRoot.tintColor
            border.width: 1
            border.color: glassRoot.borderColor
            antialiasing: true
        }
    }

    // Avatar badge: Arcade-OS logo for guest ("arcade"), crisp SVG user silhouette for other accounts
    component UserAvatar: Rectangle {
        id: avatarRoot
        property bool isGuest: true
        property real size: 34

        width: size
        height: size
        radius: size / 2
        color: isGuest ? "#EBFFFFFF" : "#DCFFFFFF"
        border.width: 1
        border.color: "#55FFFFFF"
        antialiasing: true
        clip: true

        Image {
            id: arcadeLogoImg
            visible: avatarRoot.isGuest && status === Image.Ready
            anchors.fill: parent
            anchors.margins: Math.max(3, avatarRoot.size * 0.10)
            source: root.arcadeLogoPrimary
            fillMode: Image.PreserveAspectFit
            smooth: true
            mipmap: true
            onStatusChanged: {
                if (status === Image.Error && source === root.arcadeLogoPrimary)
                    source = root.arcadeLogoSecondary;
            }
        }

        SvgIcon {
            anchors.centerIn: parent
            visible: !avatarRoot.isGuest
            iconSize: avatarRoot.size * 0.56
            strokeColor: "#334155"
            svgPath: "<path d='M20 21v-2a4 4 0 0 0-4-4H8a4 4 0 0 0-4 4v2'/><circle cx='12' cy='7' r='4'/>"
        }

        Text {
            anchors.centerIn: parent
            visible: avatarRoot.isGuest && arcadeLogoImg.status !== Image.Ready
            text: "A"
            color: "#1E293B"
            font.family: root.uiFont
            font.pixelSize: avatarRoot.size * 0.52
            font.weight: Font.Bold
        }
    }

    // Reusable macOS-style circular bottom action button with crisp SVG icon
    component MacActionBtn: Column {
        id: actionBtnRoot
        required property Item rootContainer
        required property string bgSource
        required property string label
        required property string svgPath
        signal clicked()

        spacing: 7

        Item {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 44
            height: 44

            FrostedGlass {
                anchors.fill: parent
                rootContainer: actionBtnRoot.rootContainer
                bgSource: actionBtnRoot.bgSource
                glassRadius: 22
                tintColor: actionMouse.containsMouse ? Qt.rgba(0.10, 0.12, 0.18, 0.52) : Qt.rgba(0.08, 0.10, 0.14, 0.38)
                borderColor: Qt.rgba(1, 1, 1, 0.40)
            }

            SvgIcon {
                anchors.centerIn: parent
                iconSize: 19
                strokeColor: "#F5FFFFFF"
                svgPath: actionBtnRoot.svgPath
            }

            MouseArea {
                id: actionMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: actionBtnRoot.clicked()
            }
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: actionBtnRoot.label
            color: "#F5FFFFFF"
            font.family: root.uiFont
            font.pixelSize: 11
            font.weight: Font.Medium
            style: Text.Raised
            styleColor: "#66000000"
        }
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win
            required property var modelData
            readonly property bool isPrimary: modelData === Quickshell.screens[0]
            readonly property string currentBgUrl: unsplashBg.status === Image.Ready ? root.activeWallpaper : root.fallbackWallpaper
            readonly property string currentCredit: unsplashBg.status === Image.Ready ? root.activeCredit : "Arcade Crystal · Local Wallpaper"

            property real enterProgress: 0
            property real swipeStartY: 0

            NumberAnimation {
                id: enterAnim
                target: win
                property: "enterProgress"
                from: 0
                to: 1
                duration: 460
                easing.type: Easing.OutCubic
                running: true
            }

            NumberAnimation {
                id: exitAnim
                target: win
                property: "enterProgress"
                to: 0
                duration: 320
                easing.type: Easing.InOutCubic
                running: root.launching
            }

            Connections {
                target: root
                function onLoginFailed() {
                    shakeAnim.restart();
                    passField.text = "";
                    if (win.isPrimary)
                        passField.forceActiveFocus();
                }
                function onUnlockOpenChanged() {
                    if (root.unlockOpen && !root.sessionPickerOpen && win.isPrimary)
                        passField.forceActiveFocus();
                    else if (!root.unlockOpen && win.isPrimary)
                        keyCatcher.forceActiveFocus();
                }
                function onSessionPickerOpenChanged() {
                    if (!root.sessionPickerOpen && root.unlockOpen && win.isPrimary)
                        passField.forceActiveFocus();
                }
            }

            screen: modelData
            color: "#0E1318"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: win.isPrimary ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            // Fullscreen wallpaper layer with smooth shutter blur on password / session screens
            Item {
                id: bgLayer
                anchors.fill: parent
                scale: root.launching ? 1.03 : 1.0
                Behavior on scale { NumberAnimation { duration: 320; easing.type: Easing.InOutCubic } }

                Item {
                    id: bgImages
                    anchors.fill: parent

                    Image {
                        id: fallbackBg
                        anchors.fill: parent
                        source: root.fallbackWallpaper
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                    }

                    Image {
                        id: unsplashBg
                        anchors.fill: parent
                        source: root.activeWallpaper
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        opacity: status === Image.Ready ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: 480; easing.type: Easing.OutCubic } }
                        onStatusChanged: {
                            if (status === Image.Error)
                                source = "";
                        }
                    }
                }

                MultiEffect {
                    anchors.fill: parent
                    source: bgImages
                    autoPaddingEnabled: false
                    blurEnabled: true
                    blurMax: 44
                    blur: root.unlockOpen ? 0.52 : 0.0
                    brightness: root.unlockOpen ? -0.10 : -0.02
                    Behavior on blur { NumberAnimation { duration: 360; easing.type: Easing.InOutCubic } }
                    Behavior on brightness { NumberAnimation { duration: 360; easing.type: Easing.InOutCubic } }
                }

                // Subtle top & bottom scrim for guaranteed legibility on bright/white wallpapers
                Rectangle {
                    anchors.fill: parent
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: "#4D000000" }
                        GradientStop { position: 0.30; color: "#18000000" }
                        GradientStop { position: 0.72; color: "#1E000000" }
                        GradientStop { position: 1.0; color: "#58000000" }
                    }
                }
            }

            // Capture key presses / click / swipe up anywhere on idle screen to open password prompt
            Item {
                id: keyCatcher
                anchors.fill: parent
                focus: win.isPrimary && !root.unlockOpen

                Keys.onPressed: event => {
                    if (!win.isPrimary || root.busy || root.launching) return;
                    if (event.key === Qt.Key_Escape) {
                        root.powerMenuOpen = false;
                        return;
                    }
                    root.unlockOpen = true;
                    if (event.text && event.text.length > 0 && event.key !== Qt.Key_Return && event.key !== Qt.Key_Enter) {
                        passField.text += event.text;
                    }
                    passField.forceActiveFocus();
                    event.accepted = true;
                }

                MouseArea {
                    anchors.fill: parent
                    onPressed: mouse => {
                        win.swipeStartY = mouse.y;
                        root.powerMenuOpen = false;
                    }
                    onReleased: mouse => {
                        if (!win.isPrimary) return;
                        if (win.swipeStartY - mouse.y > 40)
                            root.unlockOpen = true;
                    }
                    onClicked: {
                        if (win.isPrimary && !root.unlockOpen)
                            root.unlockOpen = true;
                    }
                }
            }

            // Top-right real system status icons inside a subtle dark-tinted glass pill for white-bg visibility
            Item {
                visible: win.isPrimary
                anchors.top: parent.top
                anchors.right: parent.right
                anchors.topMargin: 14
                anchors.rightMargin: 20
                width: statusRow.implicitWidth + 20
                height: 30
                opacity: win.enterProgress

                FrostedGlass {
                    anchors.fill: parent
                    rootContainer: win.contentItem
                    bgSource: win.currentBgUrl
                    glassRadius: 15
                    tintColor: Qt.rgba(0.06, 0.08, 0.12, 0.28)
                    borderColor: Qt.rgba(1, 1, 1, 0.24)
                }

                Row {
                    id: statusRow
                    anchors.centerIn: parent
                    spacing: 11

                    SvgIcon {
                        visible: root.btPowered
                        iconSize: 15
                        strokeColor: "#F5FFFFFF"
                        anchors.verticalCenter: parent.verticalCenter
                        svgPath: "<polyline points='6.5 6.5 17.5 17.5 12 23 12 1 17.5 6.5 6.5 17.5'/>"
                    }

                    SvgIcon {
                        visible: root.wifiConnected
                        iconSize: 16
                        strokeColor: "#F5FFFFFF"
                        anchors.verticalCenter: parent.verticalCenter
                        svgPath: "<path d='M5 12.55a11 11 0 0 1 14.08 0'/><path d='M1.42 9a16 16 0 0 1 21.16 0'/><path d='M8.53 16.11a6 6 0 0 1 6.95 0'/><line x1='12' y1='20' x2='12.01' y2='20'/>"
                    }

                    SvgIcon {
                        visible: !root.wifiConnected && root.ethConnected
                        iconSize: 15
                        strokeColor: "#F5FFFFFF"
                        anchors.verticalCenter: parent.verticalCenter
                        svgPath: "<rect x='2' y='3' width='20' height='14' rx='2'/><line x1='8' y1='21' x2='16' y2='21'/><line x1='12' y1='17' x2='12' y2='21'/>"
                    }

                    SvgIcon {
                        visible: root.hasAudioSink
                        iconSize: 16
                        strokeColor: "#F5FFFFFF"
                        anchors.verticalCenter: parent.verticalCenter
                        svgPath: root.audioMuted
                            ? "<polygon points='11 5 6 9 2 9 2 15 6 15 11 19 11 5'/><line x1='23' y1='9' x2='17' y2='15'/><line x1='17' y1='9' x2='23' y2='15'/>"
                            : "<polygon points='11 5 6 9 2 9 2 15 6 15 11 19 11 5'/><path d='M15.54 8.46a5 5 0 0 1 0 7.07'/><path d='M19.07 4.93a10 10 0 0 1 0 14.14'/>"
                    }

                    Item {
                        visible: root.hasBattery
                        width: 24; height: 13
                        anchors.verticalCenter: parent.verticalCenter
                        Rectangle {
                            x: 0; y: 1; width: 20; height: 11; radius: 3
                            color: "transparent"
                            border.width: 1.4
                            border.color: "#F5FFFFFF"
                            Rectangle {
                                x: 2; y: 2; height: 7; radius: 1.2
                                width: Math.max(2, 16 * Math.min(100, root.batteryPercent) / 100)
                                color: "#F5FFFFFF"
                            }
                        }
                        Rectangle {
                            x: 21; y: 4; width: 2; height: 5; radius: 1
                            color: "#DDFFFFFF"
                        }
                    }
                }
            }

            // Top-center large modern clock & date (slides up slightly like a shutter when password opens)
            Column {
                id: clockBlock
                anchors.top: parent.top
                anchors.topMargin: Math.max(46, win.height * 0.075)
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 2
                opacity: root.sessionPickerOpen ? 0 : win.enterProgress
                visible: opacity > 0.01
                transform: Translate {
                    y: (1 - win.enterProgress) * -14 + (root.unlockOpen ? -18 : 0)
                    Behavior on y { NumberAnimation { duration: 360; easing.type: Easing.InOutCubic } }
                }

                Behavior on opacity { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Qt.formatTime(clock.date, "hh:mm")
                    color: "#FFFFFF"
                    font.family: root.uiFont
                    font.pixelSize: Math.min(148, Math.max(96, win.height * 0.165))
                    font.weight: Font.DemiBold
                    font.letterSpacing: -4
                    style: Text.Raised
                    styleColor: "#55000000"
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Qt.formatDate(clock.date, "dddd, MMMM d")
                    color: "#F5FFFFFF"
                    font.family: root.uiFont
                    font.pixelSize: Math.min(25, Math.max(18, win.height * 0.026))
                    font.weight: Font.Medium
                    style: Text.Raised
                    styleColor: "#55000000"
                }
            }

            // 1. CENTER PASSWORD ENTRY VIEW (shutter slide-up + fade open/close transition)
            Column {
                id: centerPasswordArea
                visible: win.isPrimary && opacity > 0.01
                opacity: (root.unlockOpen && !root.sessionPickerOpen) ? win.enterProgress : 0
                scale: (root.unlockOpen && !root.sessionPickerOpen) ? 1.0 : 0.96
                width: 420
                anchors.centerIn: parent
                anchors.verticalCenterOffset: 32
                spacing: 16
                z: 15

                Behavior on opacity { NumberAnimation { duration: 320; easing.type: Easing.InOutCubic } }
                Behavior on scale { NumberAnimation { duration: 340; easing.type: Easing.OutCubic } }

                property real shakeT: 1
                readonly property real shakeX: 16 * Math.exp(-4 * shakeT) * Math.sin(shakeT * 7 * Math.PI)
                transform: Translate {
                    x: centerPasswordArea.shakeX
                    y: (root.unlockOpen && !root.sessionPickerOpen) ? 0 : win.height * 0.16
                    Behavior on y { NumberAnimation { duration: 360; easing.type: Easing.OutCubic } }
                }

                NumberAnimation {
                    id: shakeAnim
                    target: centerPasswordArea
                    property: "shakeT"
                    from: 0
                    to: 1
                    duration: 500
                }

                // Centered User Avatar + Username + Session subtitle
                Item {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: userHeaderRow.implicitWidth + 16
                    height: 56

                    Row {
                        id: userHeaderRow
                        anchors.centerIn: parent
                        spacing: 12

                        UserAvatar {
                            size: 52
                            isGuest: root.passwordless
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 1
                            Text {
                                text: root.selectedUser.trim().length ? root.selectedUser.trim() : "Select user"
                                color: "#FFFFFF"
                                font.family: root.uiFont
                                font.pixelSize: 19
                                font.weight: Font.Medium
                                style: Text.Raised
                                styleColor: "#55000000"
                            }
                            Text {
                                text: root.selectedSessionName
                                color: "#D9FFFFFF"
                                font.family: root.uiFont
                                font.pixelSize: 11
                                font.weight: Font.Normal
                                style: Text.Raised
                                styleColor: "#55000000"
                            }
                        }

                        SvgIcon {
                            iconSize: 14
                            strokeColor: "#F2FFFFFF"
                            anchors.verticalCenter: parent.verticalCenter
                            svgPath: "<polyline points='6 9 12 15 18 9'/>"
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.newSessionMode = false;
                            root.sessionPickerOpen = true;
                        }
                    }
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.passwordless ? "Press Enter to sign in" : "Enter password"
                    color: "#FFFFFF"
                    font.family: root.uiFont
                    font.pixelSize: 20
                    font.weight: Font.Normal
                    style: Text.Raised
                    styleColor: "#55000000"
                }

                // Centered dark-frosted password pill with crisp SVG eye & '>' submit button
                Item {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 280
                    height: 46

                    FrostedGlass {
                        id: passPillBox
                        anchors.fill: parent
                        rootContainer: win.contentItem
                        bgSource: win.currentBgUrl
                        glassRadius: 23
                        tintColor: root.errorText.length > 0 ? Qt.rgba(0.82, 0.18, 0.22, 0.48) : Qt.rgba(0.08, 0.10, 0.15, 0.42)
                        borderColor: root.errorText.length > 0 ? "#EEFF6B6B" : "#E6FFFFFF"

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 18
                            anchors.rightMargin: 12
                            spacing: 8

                            TextField {
                                id: passField
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                echoMode: root.showPassword ? TextInput.Normal : TextInput.Password
                                readOnly: root.busy
                                placeholderText: root.passwordless ? "Guest (optional)" : ""
                                placeholderTextColor: "#B8FFFFFF"
                                color: root.showPassword ? "#FFFFFF" : "transparent"
                                cursorVisible: root.showPassword || text.length === 0
                                selectionColor: "#66FFFFFF"
                                selectedTextColor: "transparent"
                                font.family: root.uiFont
                                font.pixelSize: 15
                                background: Item {}
                                onTextEdited: root.errorText = ""
                                onAccepted: root.submitLogin(passField.text)
                                Keys.onEscapePressed: {
                                    text = "";
                                    root.errorText = "";
                                    root.unlockOpen = false;
                                }

                                Row {
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.left: parent.left
                                    spacing: 7
                                    visible: !root.showPassword && passField.text.length > 0

                                    Repeater {
                                        model: Math.min(passField.text.length, 16)
                                        delegate: Item {
                                            required property int index
                                            width: 8
                                            height: 8
                                            scale: 0
                                            NumberAnimation on scale {
                                                from: 0; to: 1; duration: 140
                                                easing.type: Easing.OutBack; easing.overshoot: 1.3
                                                running: true
                                            }
                                            Rectangle {
                                                anchors.centerIn: parent
                                                width: 7
                                                height: 7
                                                radius: 3.5
                                                color: "#F5FFFFFF"
                                            }
                                        }
                                    }
                                }
                            }

                            // Crisp vector SVG eye / eye-off toggle
                            Item {
                                Layout.preferredWidth: 28
                                Layout.preferredHeight: 28

                                SvgIcon {
                                    anchors.centerIn: parent
                                    iconSize: 18
                                    strokeColor: "#F5FFFFFF"
                                    svgPath: root.showPassword
                                        ? "<path d='M17.94 17.94A10.07 10.07 0 0 1 12 20c-7 0-11-8-11-8a18.45 18.45 0 0 1 5.06-5.94M9.9 4.24A9.12 9.12 0 0 1 12 4c7 0 11 8 11 8a18.5 18.5 0 0 1-2.16 3.19m-6.72-1.07a3 3 0 1 1-4.24-4.24'/><line x1='1' y1='1' x2='23' y2='23'/>"
                                        : "<path d='M1 12s4-8 11-8 11 8 11 8-4 8-11 8-11-8-11-8z'/><circle cx='12' cy='12' r='3'/>"
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.showPassword = !root.showPassword
                                }
                            }
                        }
                    }

                    // Circular frosted '>' submit button
                    Item {
                        anchors.left: passPillBox.right
                        anchors.leftMargin: 12
                        anchors.verticalCenter: passPillBox.verticalCenter
                        width: 46
                        height: 46

                        FrostedGlass {
                            anchors.fill: parent
                            rootContainer: win.contentItem
                            bgSource: win.currentBgUrl
                            glassRadius: 23
                            tintColor: submitMouse.containsMouse ? Qt.rgba(0.12, 0.14, 0.20, 0.54) : Qt.rgba(0.08, 0.10, 0.14, 0.40)
                            borderColor: Qt.rgba(1, 1, 1, 0.42)
                        }

                        SvgIcon {
                            anchors.centerIn: parent
                            visible: !root.busy
                            iconSize: 18
                            strokeColor: "#F5FFFFFF"
                            svgPath: "<polyline points='9 18 15 12 9 6'/>"
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: root.busy
                            text: "…"
                            color: "#FFFFFF"
                            font.pixelSize: 16
                            font.weight: Font.DemiBold
                        }

                        MouseArea {
                            id: submitMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: !root.busy && !root.launching
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.submitLogin(passField.text)
                        }
                    }
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    visible: root.errorText.length > 0 || root.busy
                    text: root.errorText.length > 0 ? root.errorText : "Signing in…"
                    color: root.errorText.length > 0 ? "#FFD2D2" : "#F5FFFFFF"
                    font.family: root.uiFont
                    font.pixelSize: 13
                    font.weight: Font.Medium
                    style: Text.Raised
                    styleColor: "#55000000"
                }
            }

            // Bottom macOS-style Action Row on Password Screen
            Row {
                visible: win.isPrimary && opacity > 0.01
                opacity: (root.unlockOpen && !root.sessionPickerOpen) ? win.enterProgress : 0
                scale: (root.unlockOpen && !root.sessionPickerOpen) ? 1.0 : 0.94
                anchors.bottom: parent.bottom
                anchors.bottomMargin: Math.max(28, win.height * 0.045)
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 32
                z: 15

                transform: Translate {
                    y: (root.unlockOpen && !root.sessionPickerOpen) ? 0 : 28
                    Behavior on y { NumberAnimation { duration: 340; easing.type: Easing.OutCubic } }
                }

                Behavior on opacity { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
                Behavior on scale { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }

                MacActionBtn {
                    rootContainer: win.contentItem
                    bgSource: win.currentBgUrl
                    label: "Shut Down"
                    svgPath: "<path d='M18.36 6.64a9 9 0 1 1-12.73 0'/><line x1='12' y1='2' x2='12' y2='12'/>"
                    onClicked: {
                        powerProc.command = ["systemctl", "poweroff"];
                        powerProc.running = true;
                    }
                }

                MacActionBtn {
                    rootContainer: win.contentItem
                    bgSource: win.currentBgUrl
                    label: "Restart"
                    svgPath: "<polyline points='23 4 23 10 17 10'/><path d='M20.49 15a9 9 0 1 1-2.12-9.36L23 10'/>"
                    onClicked: {
                        powerProc.command = ["systemctl", "reboot"];
                        powerProc.running = true;
                    }
                }

                MacActionBtn {
                    rootContainer: win.contentItem
                    bgSource: win.currentBgUrl
                    label: "Switch Session"
                    svgPath: "<path d='M17 21v-2a4 4 0 0 0-4-4H5a4 4 0 0 0-4 4v2'/><circle cx='9' cy='7' r='4'/><path d='M23 21v-2a4 4 0 0 0-3-3.87'/><path d='M16 3.13a4 4 0 0 1 0 7.75'/>"
                    onClicked: {
                        root.newSessionMode = false;
                        root.sessionPickerOpen = true;
                    }
                }

                MacActionBtn {
                    rootContainer: win.contentItem
                    bgSource: win.currentBgUrl
                    label: "Cancel"
                    svgPath: "<line x1='18' y1='6' x2='6' y2='18'/><line x1='6' y1='6' x2='18' y2='18'/>"
                    onClicked: {
                        passField.text = "";
                        root.errorText = "";
                        root.unlockOpen = false;
                    }
                }
            }

            // 2. FULLSCREEN MACOS-STYLE SESSION / USER PICKER (with '+' circle for new session)
            Item {
                id: sessionPickerView
                visible: win.isPrimary && opacity > 0.01
                opacity: (root.unlockOpen && root.sessionPickerOpen) ? win.enterProgress : 0
                scale: (root.unlockOpen && root.sessionPickerOpen) ? 1.0 : 0.95
                anchors.fill: parent
                z: 20

                Behavior on opacity { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
                Behavior on scale { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }

                Column {
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: -20
                    spacing: 28

                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 36

                        Repeater {
                            model: root.availableUsers
                            delegate: Column {
                                id: pickerUserCol
                                required property string modelData
                                readonly property bool isCurrent: root.selectedUser === modelData
                                readonly property bool isGuest: modelData === root.passwordlessUser
                                spacing: 10

                                Item {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: 88
                                    height: 88

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: 44
                                        color: "transparent"
                                        border.width: pickerUserMouse.containsMouse || pickerUserCol.isCurrent ? 2.5 : 0
                                        border.color: "#F0FFFFFF"
                                    }

                                    UserAvatar {
                                        anchors.centerIn: parent
                                        size: 80
                                        isGuest: pickerUserCol.isGuest
                                        scale: pickerUserMouse.containsMouse ? 1.05 : 1.0
                                        Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                                    }

                                    MouseArea {
                                        id: pickerUserMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            root.selectedUser = pickerUserCol.modelData;
                                            root.errorText = "";
                                            root.newSessionMode = false;
                                            root.sessionPickerOpen = false;
                                        }
                                    }
                                }

                                Column {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    spacing: 2
                                    Text {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: pickerUserCol.isGuest ? "Guest User" : pickerUserCol.modelData
                                        color: "#FFFFFF"
                                        font.family: root.uiFont
                                        font.pixelSize: 15
                                        font.weight: Font.Medium
                                        style: Text.Raised
                                        styleColor: "#55000000"
                                    }
                                    Text {
                                        visible: pickerUserCol.isGuest
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: pickerUserCol.modelData
                                        color: "#D0FFFFFF"
                                        font.family: root.uiFont
                                        font.pixelSize: 11
                                        style: Text.Raised
                                        styleColor: "#40000000"
                                    }
                                }
                            }
                        }

                        // '+' Circle to create / start a new custom user session
                        Column {
                            spacing: 10

                            Item {
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: 88
                                height: 88

                                FrostedGlass {
                                    anchors.centerIn: parent
                                    width: 80
                                    height: 80
                                    rootContainer: win.contentItem
                                    bgSource: win.currentBgUrl
                                    glassRadius: 40
                                    tintColor: newSessMouse.containsMouse ? Qt.rgba(0.12, 0.14, 0.20, 0.52) : Qt.rgba(0.08, 0.10, 0.14, 0.38)
                                    borderColor: root.newSessionMode ? "#F0FFFFFF" : Qt.rgba(1, 1, 1, 0.42)
                                    scale: newSessMouse.containsMouse ? 1.05 : 1.0
                                    Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                                }

                                SvgIcon {
                                    anchors.centerIn: parent
                                    iconSize: 28
                                    strokeColor: "#F5FFFFFF"
                                    svgPath: "<line x1='12' y1='5' x2='12' y2='19'/><line x1='5' y1='12' x2='19' y2='12'/>"
                                }

                                MouseArea {
                                    id: newSessMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.newSessionMode = !root.newSessionMode;
                                        if (root.newSessionMode) {
                                            newSessionUserField.text = "";
                                            newSessionUserField.forceActiveFocus();
                                        }
                                    }
                                }
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: "New Session"
                                color: "#FFFFFF"
                                font.family: root.uiFont
                                font.pixelSize: 15
                                font.weight: Font.Medium
                                style: Text.Raised
                                styleColor: "#55000000"
                            }
                        }
                    }

                    // Inline New Session username input
                    Item {
                        visible: root.newSessionMode
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 280
                        height: 44

                        FrostedGlass {
                            anchors.fill: parent
                            rootContainer: win.contentItem
                            bgSource: win.currentBgUrl
                            glassRadius: 22
                            tintColor: Qt.rgba(0.08, 0.10, 0.15, 0.46)
                            borderColor: "#E6FFFFFF"
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 16
                            anchors.rightMargin: 8
                            spacing: 8

                            TextField {
                                id: newSessionUserField
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                placeholderText: "Enter username for new session"
                                placeholderTextColor: "#B0FFFFFF"
                                color: "#FFFFFF"
                                font.family: root.uiFont
                                font.pixelSize: 13
                                background: Item {}
                                onAccepted: {
                                    if (text.trim().length > 0) {
                                        root.selectedUser = text.trim();
                                        root.errorText = "";
                                        root.newSessionMode = false;
                                        root.sessionPickerOpen = false;
                                    }
                                }
                                Keys.onEscapePressed: root.newSessionMode = false
                            }

                            Rectangle {
                                Layout.preferredWidth: 30
                                Layout.preferredHeight: 30
                                radius: 15
                                color: newGoMouse.containsMouse ? "#45FFFFFF" : "#25FFFFFF"
                                SvgIcon {
                                    anchors.centerIn: parent
                                    iconSize: 15
                                    strokeColor: "#F5FFFFFF"
                                    svgPath: "<polyline points='9 18 15 12 9 6'/>"
                                }
                                MouseArea {
                                    id: newGoMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: newSessionUserField.accepted()
                                }
                            }
                        }
                    }

                    // Available Desktop Sessions selector
                    Column {
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 8

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "Desktop Session"
                            color: "#D9FFFFFF"
                            font.family: root.uiFont
                            font.pixelSize: 12
                            font.weight: Font.Medium
                            style: Text.Raised
                            styleColor: "#55000000"
                        }

                        Row {
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: 10

                            Repeater {
                                model: root.availableSessions
                                delegate: Item {
                                    id: sessItem
                                    required property var modelData
                                    readonly property bool active: root.selectedSessionName === modelData.name
                                    width: sessLabel.implicitWidth + 28
                                    height: 34

                                    FrostedGlass {
                                        anchors.fill: parent
                                        rootContainer: win.contentItem
                                        bgSource: win.currentBgUrl
                                        glassRadius: 17
                                        tintColor: sessItem.active ? Qt.rgba(0.14, 0.18, 0.25, 0.58) : Qt.rgba(0.08, 0.10, 0.14, 0.34)
                                        borderColor: sessItem.active ? "#F0FFFFFF" : Qt.rgba(1, 1, 1, 0.28)
                                    }

                                    Text {
                                        id: sessLabel
                                        anchors.centerIn: parent
                                        text: sessItem.modelData.name
                                        color: "#FFFFFF"
                                        font.family: root.uiFont
                                        font.pixelSize: 12
                                        font.weight: sessItem.active ? Font.DemiBold : Font.Normal
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            root.selectedSessionName = sessItem.modelData.name;
                                            root.selectedSessionExec = sessItem.modelData.exec;
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Bottom macOS-style Action Row on Session Picker
                Row {
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: Math.max(28, win.height * 0.045)
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 36

                    MacActionBtn {
                        rootContainer: win.contentItem
                        bgSource: win.currentBgUrl
                        label: "Shut Down"
                        svgPath: "<path d='M18.36 6.64a9 9 0 1 1-12.73 0'/><line x1='12' y1='2' x2='12' y2='12'/>"
                        onClicked: {
                            powerProc.command = ["systemctl", "poweroff"];
                            powerProc.running = true;
                        }
                    }

                    MacActionBtn {
                        rootContainer: win.contentItem
                        bgSource: win.currentBgUrl
                        label: "Restart"
                        svgPath: "<polyline points='23 4 23 10 17 10'/><path d='M20.49 15a9 9 0 1 1-2.12-9.36L23 10'/>"
                        onClicked: {
                            powerProc.command = ["systemctl", "reboot"];
                            powerProc.running = true;
                        }
                    }

                    MacActionBtn {
                        rootContainer: win.contentItem
                        bgSource: win.currentBgUrl
                        label: "Back"
                        svgPath: "<line x1='18' y1='6' x2='6' y2='18'/><line x1='6' y1='6' x2='18' y2='18'/>"
                        onClicked: {
                            root.newSessionMode = false;
                            root.sessionPickerOpen = false;
                        }
                    }
                }
            }

            // 3. IDLE BOTTOM-CENTER FROSTED USER PILL (shutter-slides upward on unlock)
            Column {
                id: idleBottomArea
                visible: win.isPrimary && opacity > 0.01
                opacity: root.unlockOpen ? 0 : win.enterProgress
                scale: root.unlockOpen ? 0.94 : 1.0
                anchors.bottom: parent.bottom
                anchors.bottomMargin: Math.max(34, win.height * 0.055)
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 12

                transform: Translate {
                    y: root.unlockOpen ? -win.height * 0.22 : 0
                    Behavior on y { NumberAnimation { duration: 360; easing.type: Easing.InOutCubic } }
                }

                Behavior on opacity { NumberAnimation { duration: 280; easing.type: Easing.InOutCubic } }
                Behavior on scale { NumberAnimation { duration: 280; easing.type: Easing.InOutCubic } }

                Item {
                    id: userPill
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.max(210, userRow.implicitWidth + 36)
                    height: 52

                    FrostedGlass {
                        anchors.fill: parent
                        rootContainer: win.contentItem
                        bgSource: win.currentBgUrl
                        glassRadius: 26
                        tintColor: userPillMouse.containsMouse ? Qt.rgba(0.10, 0.12, 0.18, 0.48) : Qt.rgba(0.08, 0.10, 0.14, 0.36)
                        borderColor: Qt.rgba(1, 1, 1, 0.38)
                    }

                    Row {
                        id: userRow
                        anchors.centerIn: parent
                        spacing: 10

                        UserAvatar {
                            size: 32
                            isGuest: root.passwordless
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.selectedUser.trim().length ? root.selectedUser.trim() : "Select user"
                            color: "#FFFFFF"
                            font.family: root.uiFont
                            font.pixelSize: 16
                            font.weight: Font.Medium
                            style: Text.Raised
                            styleColor: "#40000000"
                        }

                        SvgIcon {
                            iconSize: 13
                            strokeColor: "#F0FFFFFF"
                            anchors.verticalCenter: parent.verticalCenter
                            svgPath: "<polyline points='6 9 12 15 18 9'/>"
                        }
                    }

                    MouseArea {
                        id: userPillMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.unlockOpen = true
                    }
                }

                Column {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 2

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "Swipe or press any key to unlock"
                        color: "#F5FFFFFF"
                        font.family: root.uiFont
                        font.pixelSize: 12
                        font.weight: Font.Normal
                        style: Text.Raised
                        styleColor: "#55000000"
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: root.passwordless ? "Guest" : "Password"
                        color: "#DDFFFFFF"
                        font.family: root.uiFont
                        font.pixelSize: 11
                        font.weight: Font.Medium
                        style: Text.Raised
                        styleColor: "#55000000"
                    }
                }
            }

            // Bottom-left Image Credit pill (visible on white/bright backgrounds too)
            Item {
                visible: win.isPrimary
                anchors.left: parent.left
                anchors.bottom: parent.bottom
                anchors.leftMargin: 22
                anchors.bottomMargin: 22
                width: creditRow.implicitWidth + 20
                height: 28
                opacity: win.enterProgress * 0.92
                z: 15

                FrostedGlass {
                    anchors.fill: parent
                    rootContainer: win.contentItem
                    bgSource: win.currentBgUrl
                    glassRadius: 14
                    tintColor: Qt.rgba(0.06, 0.08, 0.12, 0.32)
                    borderColor: Qt.rgba(1, 1, 1, 0.22)
                }

                Row {
                    id: creditRow
                    anchors.centerIn: parent
                    spacing: 6

                    SvgIcon {
                        iconSize: 12
                        strokeColor: "#E6FFFFFF"
                        anchors.verticalCenter: parent.verticalCenter
                        svgPath: "<path d='M23 19a2 2 0 0 1-2 2H3a2 2 0 0 1-2-2V8a2 2 0 0 1 2-2h4l2-3h6l2 3h4a2 2 0 0 1 2 2z'/><circle cx='12' cy='13' r='4'/>"
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: win.currentCredit
                        color: "#E6FFFFFF"
                        font.family: root.uiFont
                        font.pixelSize: 11
                        font.weight: Font.Normal
                    }
                }
            }

            // Idle screen bottom-right Power Menu popover
            Item {
                visible: win.isPrimary && !root.unlockOpen && root.powerMenuOpen
                z: 25
                anchors.right: parent.right
                anchors.bottom: powerBtn.top
                anchors.rightMargin: 24
                anchors.bottomMargin: 10
                width: 156
                height: 86

                FrostedGlass {
                    anchors.fill: parent
                    rootContainer: win.contentItem
                    bgSource: win.currentBgUrl
                    glassRadius: 18
                    tintColor: Qt.rgba(0.08, 0.10, 0.14, 0.68)
                    borderColor: Qt.rgba(1, 1, 1, 0.30)
                }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 8
                    spacing: 4

                    Repeater {
                        model: [
                            { label: "Restart", command: ["systemctl", "reboot"] },
                            { label: "Shut down", command: ["systemctl", "poweroff"] }
                        ]
                        delegate: Rectangle {
                            id: powerActionItem
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 11
                            color: pItemMouse.containsMouse ? "#28FFFFFF" : "transparent"

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.left: parent.left
                                anchors.leftMargin: 12
                                text: powerActionItem.modelData.label
                                color: "#FFFFFF"
                                font.family: root.uiFont
                                font.pixelSize: 13
                                font.weight: Font.Medium
                            }

                            MouseArea {
                                id: pItemMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.powerMenuOpen = false;
                                    powerProc.command = powerActionItem.modelData.command;
                                    powerProc.running = true;
                                }
                            }
                        }
                    }
                }
            }

            // Idle screen bottom-right circular frosted Power Button
            Item {
                id: powerBtn
                visible: win.isPrimary && !root.unlockOpen
                z: 15
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.rightMargin: 24
                anchors.bottomMargin: 22
                width: 42
                height: 42
                opacity: win.enterProgress

                FrostedGlass {
                    anchors.fill: parent
                    rootContainer: win.contentItem
                    bgSource: win.currentBgUrl
                    glassRadius: 21
                    tintColor: powerBtnMouse.containsMouse ? Qt.rgba(0.12, 0.14, 0.20, 0.52) : Qt.rgba(0.08, 0.10, 0.14, 0.38)
                    borderColor: Qt.rgba(1, 1, 1, 0.40)
                }

                SvgIcon {
                    anchors.centerIn: parent
                    iconSize: 18
                    strokeColor: "#F5FFFFFF"
                    svgPath: "<path d='M18.36 6.64a9 9 0 1 1-12.73 0'/><line x1='12' y1='2' x2='12' y2='12'/>"
                }

                MouseArea {
                    id: powerBtnMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.powerMenuOpen = !root.powerMenuOpen
                }
            }
        }
    }
}
