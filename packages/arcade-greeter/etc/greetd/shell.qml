pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Shapes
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
    property bool powerBtnHovered: false
    property bool powerPanelHovered: false
    property bool transitionActive: false

    onUnlockOpenChanged: {
        transitionActive = true;
        transitionTimer.restart();
    }
    onSessionPickerOpenChanged: {
        transitionActive = true;
        transitionTimer.restart();
    }
    onPowerMenuOpenChanged: {
        transitionActive = true;
        transitionTimer.restart();
    }

    Timer {
        id: transitionTimer
        interval: 420
        onTriggered: root.transitionActive = false
    }

    // Real system status properties
    property bool wifiConnected: false
    property bool hasWifiHardware: false
    property bool ethConnected: false
    property bool btPowered: false
    property bool capsLockOn: false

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
        command: ["sh", "-c", "wifi=0; has_wifi=0; for d in /sys/class/net/*; do if [ -d \"$d/wireless\" ]; then has_wifi=1; [ \"$(cat \"$d/operstate\" 2>/dev/null)\" = \"up\" ] && wifi=1; fi; done; eth=0; for d in /sys/class/net/*; do [ ! -d \"$d/wireless\" ] && [ \"$(basename \"$d\")\" != \"lo\" ] && [ \"$(cat \"$d/operstate\" 2>/dev/null)\" = \"up\" ] && eth=1; done; bt=0; if [ -d /sys/class/bluetooth ] && ls /sys/class/bluetooth/hci* >/dev/null 2>&1; then if command -v bluetoothctl >/dev/null 2>&1 && bluetoothctl show 2>/dev/null | grep -q \"Powered: yes\"; then bt=1; fi; fi; caps=0; for f in /sys/class/leds/*capslock/brightness; do [ -f \"$f\" ] && [ \"$(cat \"$f\" 2>/dev/null)\" = \"1\" ] && caps=1; done; echo \"$wifi $has_wifi $eth $bt $caps\""]
        stdout: StdioCollector {
            onStreamFinished: {
                const parts = text.trim().split(/\s+/);
                if (parts.length >= 5) {
                    root.wifiConnected = parts[0] === "1";
                    root.hasWifiHardware = parts[1] === "1";
                    root.ethConnected = parts[2] === "1";
                    root.btPowered = parts[3] === "1";
                    root.capsLockOn = parts[4] === "1";
                }
            }
        }
    }

    Process {
        id: capsProc
        command: ["sh", "-c", "caps=0; for f in /sys/class/leds/*capslock/brightness; do [ -f \"$f\" ] && [ \"$(cat \"$f\" 2>/dev/null)\" = \"1\" ] && caps=1; done; echo \"$caps\""]
        stdout: StdioCollector {
            onStreamFinished: root.capsLockOn = text.trim() === "1"
        }
    }

    Timer {
        running: root.unlockOpen && !root.sessionPickerOpen
        repeat: true
        interval: 300
        onTriggered: {
            if (!capsProc.running)
                capsProc.running = true;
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

    Timer {
        id: powerCloseTimer
        interval: 220
        onTriggered: {
            if (!root.powerPanelHovered && !root.powerBtnHovered)
                root.powerMenuOpen = false;
        }
    }

    Process {
        id: powerProc
    }

    Timer {
        id: launchTimer
        interval: 320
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

    // Concave quarter-circle fillet for smooth curved inner corners and edge S-curves
    component CornerFillet: Item {
        id: filletRoot
        property real filletSize: 16
        property color filletColor: "#14171F"
        width: filletSize
        height: filletSize

        Shape {
            width: 16
            height: 16
            scale: filletRoot.filletSize / 16.0
            transformOrigin: Item.TopLeft
            antialiasing: true
            layer.enabled: true
            layer.samples: 4
            ShapePath {
                strokeColor: "transparent"
                fillColor: filletRoot.filletColor
                PathSvg { path: "M 0 0 L 16 0 A 16 16 0 0 0 0 16 Z" }
            }
        }
    }

    // Native GPU-antialiased vector SVG path icon (zero external SVG plugin dependency)
    component VectorIcon: Item {
        id: vIcon
        required property string svgPath
        property real iconSize: 20
        property color strokeColor: "#F5FFFFFF"
        property color fillColor: "transparent"
        property real strokeWidth: 1.9

        width: iconSize
        height: iconSize

        Shape {
            width: 24
            height: 24
            scale: vIcon.iconSize / 24.0
            transformOrigin: Item.TopLeft
            antialiasing: true
            layer.enabled: true
            layer.samples: 4

            ShapePath {
                strokeColor: vIcon.strokeColor
                fillColor: vIcon.fillColor
                strokeWidth: vIcon.strokeWidth
                capStyle: ShapePath.RoundCap
                joinStyle: ShapePath.RoundJoin
                PathSvg { path: vIcon.svgPath }
            }
        }
    }

    // iOS-style frosted glass surface with live backdrop blur + smoked tint
    component GlassSurface: Item {
        id: glassRoot
        property Item blurSource: null
        property Item rootContainer: null
        property real radius: 24
        property color topTint: Qt.rgba(0.14, 0.17, 0.22, 0.34)
        property color bottomTint: Qt.rgba(0.08, 0.10, 0.14, 0.44)
        property color rimColor: Qt.rgba(1, 1, 1, 0.36)

        property point mappedPos: Qt.point(0, 0)
        function updateMappedPos() {
            if (blurSource && rootContainer && width > 0 && height > 0)
                mappedPos = glassRoot.mapToItem(rootContainer, 0, 0);
        }

        Component.onCompleted: Qt.callLater(updateMappedPos)
        onXChanged: updateMappedPos()
        onYChanged: updateMappedPos()
        onWidthChanged: updateMappedPos()
        onHeightChanged: updateMappedPos()
        onVisibleChanged: if (visible) Qt.callLater(updateMappedPos)

        FrameAnimation {
            running: glassRoot.blurSource !== null && glassRoot.rootContainer !== null && glassRoot.visible && (root.transitionActive || glassRoot.opacity < 0.999)
            onTriggered: glassRoot.updateMappedPos()
        }

        Connections {
            target: root
            function onTransitionActiveChanged() {
                if (!root.transitionActive)
                    glassRoot.updateMappedPos();
            }
        }

        ShaderEffectSource {
            id: bgSlice
            anchors.fill: parent
            visible: false
            sourceItem: glassRoot.blurSource
            sourceRect: Qt.rect(glassRoot.mappedPos.x, glassRoot.mappedPos.y, glassRoot.width, glassRoot.height)
            live: true
        }

        Rectangle {
            id: pillMask
            anchors.fill: parent
            radius: glassRoot.radius
            color: "#FFFFFF"
            visible: false
            layer.enabled: true
        }

        MultiEffect {
            anchors.fill: parent
            visible: glassRoot.blurSource !== null && glassRoot.rootContainer !== null
            source: bgSlice
            autoPaddingEnabled: false
            maskEnabled: true
            maskSource: pillMask
        }

        Rectangle {
            anchors.fill: parent
            radius: glassRoot.radius
            antialiasing: true
            border.width: 1
            border.color: glassRoot.rimColor
            gradient: Gradient {
                GradientStop { position: 0.0; color: glassRoot.topTint }
                GradientStop { position: 1.0; color: glassRoot.bottomTint }
            }
        }
    }

    // Avatar badge: Arcade-OS logo for guest ("arcade"), crisp vector user silhouette for other accounts
    component UserAvatar: Rectangle {
        id: avatarRoot
        property bool isGuest: true
        property real size: 34

        width: size
        height: size
        radius: size / 2
        color: isGuest ? "#EBFFFFFF" : "#DCFFFFFF"
        border.width: 1
        border.color: "#66FFFFFF"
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

        VectorIcon {
            anchors.centerIn: parent
            visible: !avatarRoot.isGuest
            iconSize: avatarRoot.size * 0.56
            strokeColor: "#334155"
            svgPath: "M20 21 L20 19 A4 4 0 0 0 16 15 L8 15 A4 4 0 0 0 4 19 L4 21 M12 11 A4 4 0 1 0 12 3 A4 4 0 1 0 12 11"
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

    // Reusable macOS-style circular bottom action button with crisp vector icon
    component MacActionBtn: Column {
        id: actionBtnRoot
        property Item blurSource: null
        property Item rootContainer: null
        required property string label
        required property string svgPath
        signal clicked()

        spacing: 7

        GlassSurface {
            anchors.horizontalCenter: parent.horizontalCenter
            blurSource: actionBtnRoot.blurSource
            rootContainer: actionBtnRoot.rootContainer
            width: 44
            height: 44
            radius: 22
            topTint: actionMouse.containsMouse ? Qt.rgba(0.22, 0.25, 0.32, 0.52) : Qt.rgba(0.14, 0.16, 0.22, 0.36)
            bottomTint: actionMouse.containsMouse ? Qt.rgba(0.14, 0.17, 0.22, 0.60) : Qt.rgba(0.08, 0.10, 0.14, 0.46)
            rimColor: Qt.rgba(1, 1, 1, 0.40)

            VectorIcon {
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

            // Fullscreen wallpaper layer with smooth shutter blur & launch fade
            Item {
                id: bgLayer
                anchors.fill: parent
                opacity: win.enterProgress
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

                // Fullscreen iOS-style pre-blurred source for GlassSurface pills
                MultiEffect {
                    id: bgBlurredFull
                    anchors.fill: parent
                    source: bgImages
                    autoPaddingEnabled: false
                    blurEnabled: true
                    blurMax: 64
                    blur: 0.88
                    saturation: 0.22
                    visible: false
                    layer.enabled: true
                }

                MultiEffect {
                    anchors.fill: parent
                    source: bgImages
                    autoPaddingEnabled: false
                    blurEnabled: true
                    blurMax: 48
                    blur: root.launching ? 0.0 : (root.unlockOpen ? 0.56 : 0.0)
                    brightness: root.launching ? 0.0 : (root.unlockOpen ? -0.10 : -0.02)
                    Behavior on blur { NumberAnimation { duration: 360; easing.type: Easing.InOutCubic } }
                    Behavior on brightness { NumberAnimation { duration: 360; easing.type: Easing.InOutCubic } }
                }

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

            // Top-right dark edge-docked Status Bar (expands smoothly with curved edges to show date & time on password screen)
            Item {
                id: topStatusDock
                visible: win.isPrimary
                z: 29
                anchors.top: parent.top
                anchors.right: parent.right
                anchors.topMargin: 8
                anchors.rightMargin: 8
                width: statusRow.implicitWidth + 28
                height: 34
                opacity: win.enterProgress

                Behavior on width { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }

                // Dark curved tab growing seamlessly from top & right dark page edge
                Rectangle {
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.topMargin: -18
                    anchors.rightMargin: -18
                    width: parent.width + 18
                    height: parent.height + 18
                    radius: 18
                    antialiasing: true
                    color: "#14171F"
                }

                // Smooth S-curve fillet where left side of status bar meets top page edge
                CornerFillet {
                    anchors.top: parent.top
                    anchors.right: parent.left
                    filletSize: 14
                    rotation: 90
                }

                // Smooth S-curve fillet where bottom of status bar meets right page edge
                CornerFillet {
                    anchors.top: parent.bottom
                    anchors.right: parent.right
                    filletSize: 14
                    rotation: 90
                }

                Row {
                    id: statusRow
                    anchors.centerIn: parent
                    spacing: 12

                    VectorIcon {
                        visible: root.btPowered
                        iconSize: 15
                        strokeColor: "#F5FFFFFF"
                        anchors.verticalCenter: parent.verticalCenter
                        svgPath: "M6.5 6.5 L17.5 17.5 L12 23 L12 1 L17.5 6.5 L6.5 17.5"
                    }

                    // Always show Wi-Fi status (connected vs offline/disconnected)
                    Row {
                        spacing: 5
                        anchors.verticalCenter: parent.verticalCenter

                        VectorIcon {
                            iconSize: 15
                            strokeColor: root.wifiConnected ? "#F5FFFFFF" : "#99FFFFFF"
                            anchors.verticalCenter: parent.verticalCenter
                            svgPath: root.wifiConnected
                                ? "M5 12.55 A11 11 0 0 1 19.08 12.55 M1.42 9 A16 16 0 0 1 22.58 9 M8.53 16.11 A6 6 0 0 1 15.48 16.11 M12 20 L12.01 20"
                                : "M1 1 L23 23 M16.72 11.06 A10.94 10.94 0 0 1 19 12.55 M5 12.55 A10.94 10.94 0 0 1 10.17 10.22 M10.71 5.05 A16 16 0 0 1 22.58 9 M1.42 9 A15.91 15.91 0 0 1 6.18 6.18 M8.53 16.11 A6 6 0 0 1 15.48 16.11 M12 20 L12.01 20"
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.wifiConnected ? "Wi-Fi" : (root.ethConnected ? "Wired" : "Offline")
                            color: root.wifiConnected ? "#F0FFFFFF" : "#AAFFFFFF"
                            font.family: root.uiFont
                            font.pixelSize: 11
                            font.weight: Font.Medium
                        }
                    }

                    VectorIcon {
                        visible: root.hasAudioSink
                        iconSize: 15
                        strokeColor: "#F5FFFFFF"
                        anchors.verticalCenter: parent.verticalCenter
                        svgPath: root.audioMuted
                            ? "M11 5 L6 9 L2 9 L2 15 L6 15 L11 19 Z M23 9 L17 15 M17 9 L23 15"
                            : "M11 5 L6 9 L2 9 L2 15 L6 15 L11 19 Z M15.54 8.46 A5 5 0 0 1 15.54 15.54 M19.07 4.93 A10 10 0 0 1 19.07 19.07"
                    }

                    // Battery % + icon (only shown on laptops with a battery)
                    Row {
                        visible: root.hasBattery
                        spacing: 5
                        anchors.verticalCenter: parent.verticalCenter

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.batteryPercent + "%"
                            color: "#F0FFFFFF"
                            font.family: root.uiFont
                            font.pixelSize: 11
                            font.weight: Font.Medium
                        }

                        Item {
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
                                    color: root.batteryPercent <= 15 ? "#FF5C5C" : "#F5FFFFFF"
                                }
                            }
                            Rectangle {
                                x: 21; y: 4; width: 2; height: 5; radius: 1
                                color: "#DDFFFFFF"
                            }
                        }
                    }

                    // Date & Time shifted into top bar when password / session screen is active
                    Rectangle {
                        visible: root.unlockOpen
                        width: 1
                        height: 14
                        color: "#38FFFFFF"
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Text {
                        visible: root.unlockOpen
                        anchors.verticalCenter: parent.verticalCenter
                        text: Qt.formatDate(clock.date, "ddd MMM d") + "  " + Qt.formatTime(clock.date, "hh:mm")
                        color: "#F5FFFFFF"
                        font.family: root.uiFont
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                    }
                }
            }

            // Top-center large modern clock & date (hidden when password / session screen opens)
            Column {
                id: clockBlock
                anchors.top: parent.top
                anchors.topMargin: Math.max(46, win.height * 0.075)
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 2
                opacity: root.unlockOpen ? 0 : win.enterProgress
                visible: opacity > 0.01
                transform: Translate {
                    y: (1 - win.enterProgress) * -14 + (root.unlockOpen ? -36 : 0)
                    Behavior on y { NumberAnimation { duration: 320; easing.type: Easing.InOutCubic } }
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

                // Centered User Avatar + Username + Session subtitle (no chevron arrow)
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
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

                // Centered frosted password pill with crisp vector eye & '>' submit button
                Item {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 280
                    height: 46

                    GlassSurface {
                        id: passPillBox
                        anchors.fill: parent
                        blurSource: bgBlurredFull
                        rootContainer: win.contentItem
                        radius: 23
                        topTint: root.errorText.length > 0 ? Qt.rgba(0.82, 0.18, 0.22, 0.48) : Qt.rgba(0.14, 0.17, 0.22, 0.36)
                        bottomTint: root.errorText.length > 0 ? Qt.rgba(0.72, 0.14, 0.18, 0.56) : Qt.rgba(0.08, 0.10, 0.14, 0.46)
                        rimColor: root.errorText.length > 0 ? "#EEFF6B6B" : "#E6FFFFFF"

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 18
                            anchors.rightMargin: 12
                            spacing: 8

                            TextField {
                                id: passField
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                clip: true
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
                                Keys.onPressed: event => {
                                    if (event.key === Qt.Key_CapsLock && !capsProc.running)
                                        capsProc.running = true;
                                }
                                Keys.onEscapePressed: {
                                    text = "";
                                    root.errorText = "";
                                    root.unlockOpen = false;
                                }

                                Item {
                                    anchors.fill: parent
                                    clip: true
                                    visible: !root.showPassword && passField.text.length > 0

                                    Row {
                                        id: passShapeRow
                                        anchors.verticalCenter: parent.verticalCenter
                                        x: Math.min(0, parent.width - implicitWidth)
                                        spacing: 7

                                        Repeater {
                                            model: 32
                                            delegate: Item {
                                                id: shapeItem
                                                required property int index
                                                readonly property bool active: index < passField.text.length
                                                width: active ? 9 : 0
                                                height: 9
                                                visible: active
                                                scale: active ? 1 : 0
                                                Behavior on scale {
                                                    NumberAnimation {
                                                        duration: 140
                                                        easing.type: Easing.OutBack
                                                        easing.overshoot: 1.3
                                                    }
                                                }

                                                // 0: Circle, 1: Rounded Square, 2: Diamond
                                                Rectangle {
                                                    anchors.centerIn: parent
                                                    visible: shapeItem.index % 4 !== 3
                                                    width: (shapeItem.index % 4 === 2) ? 7.5 : 8.5
                                                    height: (shapeItem.index % 4 === 2) ? 7.5 : 8.5
                                                    radius: (shapeItem.index % 4 === 0) ? 4.25 : ((shapeItem.index % 4 === 1) ? 2 : 1.5)
                                                    rotation: (shapeItem.index % 4 === 2) ? 45 : 0
                                                    color: "#F5FFFFFF"
                                                    antialiasing: true
                                                }

                                                // 3: Triangle
                                                Shape {
                                                    anchors.centerIn: parent
                                                    visible: shapeItem.index % 4 === 3
                                                    width: 9
                                                    height: 9
                                                    antialiasing: true
                                                    layer.enabled: true
                                                    layer.samples: 4
                                                    ShapePath {
                                                        strokeColor: "transparent"
                                                        fillColor: "#F5FFFFFF"
                                                        PathSvg { path: "M4.5 0.5 L9 8.5 L0 8.5 Z" }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            // Crisp vector eye / eye-off toggle
                            Item {
                                Layout.preferredWidth: 28
                                Layout.preferredHeight: 28

                                VectorIcon {
                                    anchors.centerIn: parent
                                    iconSize: 18
                                    strokeColor: "#F5FFFFFF"
                                    svgPath: root.showPassword
                                        ? "M17.94 17.94 A10.07 10.07 0 0 1 12 20 C5 20 1 12 1 12 A18.45 18.45 0 0 1 6.06 6.06 M9.9 4.24 A9.12 9.12 0 0 1 12 4 C19 4 23 12 23 12 A18.5 18.5 0 0 1 20.84 15.19 M1 1 L23 23"
                                        : "M1 12 C4 6 8 4 12 4 C16 4 20 6 23 12 C20 18 16 20 12 20 C8 20 4 18 1 12 Z M12 9 A3 3 0 1 0 12 15 A3 3 0 1 0 12 9"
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
                    GlassSurface {
                        blurSource: bgBlurredFull
                        rootContainer: win.contentItem
                        anchors.left: passPillBox.right
                        anchors.leftMargin: 12
                        anchors.verticalCenter: passPillBox.verticalCenter
                        width: 46
                        height: 46
                        radius: 23
                        topTint: submitMouse.containsMouse ? Qt.rgba(0.22, 0.25, 0.32, 0.52) : Qt.rgba(0.14, 0.17, 0.22, 0.36)
                        bottomTint: submitMouse.containsMouse ? Qt.rgba(0.14, 0.17, 0.22, 0.60) : Qt.rgba(0.08, 0.10, 0.14, 0.46)
                        rimColor: Qt.rgba(1, 1, 1, 0.42)

                        VectorIcon {
                            anchors.centerIn: parent
                            visible: !root.busy
                            iconSize: 18
                            strokeColor: "#F5FFFFFF"
                            svgPath: "M9 18 L15 12 L9 6"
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

                // Caps Lock active warning pill
                GlassSurface {
                    visible: root.capsLockOn
                    blurSource: bgBlurredFull
                    rootContainer: win.contentItem
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: capsRow.implicitWidth + 22
                    height: 28
                    radius: 14
                    topTint: Qt.rgba(0.95, 0.70, 0.18, 0.30)
                    bottomTint: Qt.rgba(0.85, 0.55, 0.10, 0.38)
                    rimColor: Qt.rgba(1, 0.85, 0.45, 0.55)

                    Row {
                        id: capsRow
                        anchors.centerIn: parent
                        spacing: 6

                        VectorIcon {
                            iconSize: 13
                            strokeColor: "#FFF3C4"
                            anchors.verticalCenter: parent.verticalCenter
                            svgPath: "M12 3 L4 11 L9 11 L9 17 L15 17 L15 11 L20 11 Z M7 21 L17 21"
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Caps lock is active"
                            color: "#FFF7DB"
                            font.family: root.uiFont
                            font.pixelSize: 12
                            font.weight: Font.Medium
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
                    blurSource: bgBlurredFull
                    rootContainer: win.contentItem
                    label: "Shut Down"
                    svgPath: "M18.36 6.64 A9 9 0 1 1 5.64 6.64 M12 2 L12 12"
                    onClicked: {
                        powerProc.command = ["systemctl", "poweroff"];
                        powerProc.running = true;
                    }
                }

                MacActionBtn {
                    blurSource: bgBlurredFull
                    rootContainer: win.contentItem
                    label: "Restart"
                    svgPath: "M23 4 L23 10 L17 10 M20.49 15 A9 9 0 1 1 18.37 5.64 L23 10"
                    onClicked: {
                        powerProc.command = ["systemctl", "reboot"];
                        powerProc.running = true;
                    }
                }

                MacActionBtn {
                    blurSource: bgBlurredFull
                    rootContainer: win.contentItem
                    label: "Switch Session"
                    svgPath: "M17 21 L17 19 A4 4 0 0 0 13 15 L5 15 A4 4 0 0 0 1 19 L1 21 M9 11 A4 4 0 1 0 9 3 A4 4 0 1 0 9 11 M23 21 L23 19 A4 4 0 0 0 20 15.13 M16 3.13 A4 4 0 0 1 16 10.87"
                    onClicked: {
                        root.newSessionMode = false;
                        root.sessionPickerOpen = true;
                    }
                }

                MacActionBtn {
                    blurSource: bgBlurredFull
                    rootContainer: win.contentItem
                    label: "Cancel"
                    svgPath: "M18 6 L6 18 M6 6 L18 18"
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

                                GlassSurface {
                                    anchors.centerIn: parent
                                    width: 80
                                    height: 80
                                    radius: 40
                                    topTint: newSessMouse.containsMouse ? Qt.rgba(0.22, 0.25, 0.32, 0.58) : Qt.rgba(0.14, 0.17, 0.22, 0.44)
                                    bottomTint: newSessMouse.containsMouse ? Qt.rgba(0.14, 0.17, 0.22, 0.66) : Qt.rgba(0.08, 0.10, 0.14, 0.54)
                                    rimColor: root.newSessionMode ? "#F0FFFFFF" : Qt.rgba(1, 1, 1, 0.42)
                                    scale: newSessMouse.containsMouse ? 1.05 : 1.0
                                    Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

                                    VectorIcon {
                                        anchors.centerIn: parent
                                        iconSize: 28
                                        strokeColor: "#F5FFFFFF"
                                        svgPath: "M12 5 L12 19 M5 12 L19 12"
                                    }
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
                    GlassSurface {
                        visible: root.newSessionMode
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 280
                        height: 44
                        radius: 22
                        rimColor: "#E6FFFFFF"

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
                                VectorIcon {
                                    anchors.centerIn: parent
                                    iconSize: 15
                                    strokeColor: "#F5FFFFFF"
                                    svgPath: "M9 18 L15 12 L9 6"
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
                                delegate: GlassSurface {
                                    id: sessItem
                                    required property var modelData
                                    readonly property bool active: root.selectedSessionName === modelData.name
                                    width: sessLabel.implicitWidth + 28
                                    height: 34
                                    radius: 17
                                    topTint: sessItem.active ? Qt.rgba(0.22, 0.26, 0.34, 0.68) : Qt.rgba(0.12, 0.14, 0.18, 0.42)
                                    bottomTint: sessItem.active ? Qt.rgba(0.14, 0.18, 0.24, 0.74) : Qt.rgba(0.08, 0.10, 0.14, 0.50)
                                    rimColor: sessItem.active ? "#F0FFFFFF" : Qt.rgba(1, 1, 1, 0.28)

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
                        label: "Shut Down"
                        svgPath: "M18.36 6.64 A9 9 0 1 1 5.64 6.64 M12 2 L12 12"
                        onClicked: {
                            powerProc.command = ["systemctl", "poweroff"];
                            powerProc.running = true;
                        }
                    }

                    MacActionBtn {
                        label: "Restart"
                        svgPath: "M23 4 L23 10 L17 10 M20.49 15 A9 9 0 1 1 18.37 5.64 L23 10"
                        onClicked: {
                            powerProc.command = ["systemctl", "reboot"];
                            powerProc.running = true;
                        }
                    }

                    MacActionBtn {
                        label: "Back"
                        svgPath: "M18 6 L6 18 M6 6 L18 18"
                        onClicked: {
                            root.newSessionMode = false;
                            root.sessionPickerOpen = false;
                        }
                    }
                }
            }

            // 3. IDLE BOTTOM-CENTER USER PILL (shutter-slides upward on unlock)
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

                GlassSurface {
                    id: userPill
                    blurSource: bgBlurredFull
                    rootContainer: win.contentItem
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 6 + 40 + 12 + idleUserName.implicitWidth + 20
                    height: 52
                    radius: 26
                    topTint: userPillMouse.containsMouse ? Qt.rgba(0.20, 0.24, 0.30, 0.46) : Qt.rgba(0.14, 0.17, 0.22, 0.34)
                    bottomTint: userPillMouse.containsMouse ? Qt.rgba(0.12, 0.14, 0.20, 0.54) : Qt.rgba(0.08, 0.10, 0.14, 0.42)
                    rimColor: Qt.rgba(1, 1, 1, 0.40)

                    UserAvatar {
                        id: idleAvatar
                        size: 40
                        isGuest: root.passwordless
                        anchors.left: parent.left
                        anchors.leftMargin: 6
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Text {
                        id: idleUserName
                        anchors.left: idleAvatar.right
                        anchors.leftMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.selectedUser.trim().length ? root.selectedUser.trim() : "Select user"
                        color: "#FFFFFF"
                        font.family: root.uiFont
                        font.pixelSize: 16
                        font.weight: Font.Medium
                        style: Text.Raised
                        styleColor: "#40000000"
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

            // Bottom-left Image Credit pill
            GlassSurface {
                visible: win.isPrimary
                blurSource: bgBlurredFull
                rootContainer: win.contentItem
                anchors.left: parent.left
                anchors.bottom: parent.bottom
                anchors.leftMargin: 22
                anchors.bottomMargin: 22
                width: creditRow.implicitWidth + 22
                height: 28
                radius: 14
                opacity: win.enterProgress * 0.92
                z: 15
                topTint: Qt.rgba(0.10, 0.12, 0.16, 0.30)
                bottomTint: Qt.rgba(0.06, 0.08, 0.12, 0.40)
                rimColor: Qt.rgba(1, 1, 1, 0.26)

                Row {
                    id: creditRow
                    anchors.centerIn: parent
                    spacing: 6

                    VectorIcon {
                        iconSize: 13
                        strokeColor: "#E6FFFFFF"
                        anchors.verticalCenter: parent.verticalCenter
                        svgPath: "M23 19 A2 2 0 0 1 21 21 L3 21 A2 2 0 0 1 1 19 L1 8 A2 2 0 0 1 3 6 L7 6 L9 3 L15 3 L17 6 L21 6 A2 2 0 0 1 23 8 Z M12 17 A4 4 0 1 0 12 9 A4 4 0 1 0 12 17"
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

            // Always-dark outer page border frame with curved inner corners (no theme switching)
            Item {
                id: pageFrame
                visible: win.isPrimary
                anchors.fill: parent
                z: 28
                opacity: win.enterProgress

                Rectangle {
                    anchors.fill: parent
                    color: "transparent"
                    border.width: 8
                    border.color: "#14171F"
                }

                // Smooth curved inner corners around the entire viewport
                CornerFillet { anchors.top: parent.top; anchors.left: parent.left; anchors.topMargin: 8; anchors.leftMargin: 8; filletSize: 18; rotation: 0 }
                CornerFillet { anchors.top: parent.top; anchors.right: parent.right; anchors.topMargin: 8; anchors.rightMargin: 8; filletSize: 18; rotation: 90 }
                CornerFillet { anchors.bottom: parent.bottom; anchors.right: parent.right; anchors.bottomMargin: 8; anchors.rightMargin: 8; filletSize: 18; rotation: 180 }
                CornerFillet { anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.bottomMargin: 8; anchors.leftMargin: 8; filletSize: 18; rotation: 270 }
            }

            // Right-wall bottom-attached always-dark Power Panel with smooth curved edges
            Item {
                id: powerWallPanel
                visible: win.isPrimary && !root.unlockOpen && width > 1
                z: 29
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.rightMargin: 8
                anchors.bottomMargin: 20
                width: root.powerMenuOpen ? 168 : 0
                height: 158
                opacity: root.powerMenuOpen ? 1 : 0

                Behavior on width { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
                Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

                HoverHandler {
                    onHoveredChanged: {
                        root.powerPanelHovered = hovered;
                        if (hovered)
                            powerCloseTimer.stop();
                        else
                            powerCloseTimer.restart();
                    }
                }

                // Smooth S-curve fillets where panel meets the right dark edge
                CornerFillet {
                    anchors.bottom: parent.top
                    anchors.right: parent.right
                    filletSize: 14
                    rotation: 180
                }
                CornerFillet {
                    anchors.top: parent.bottom
                    anchors.right: parent.right
                    filletSize: 14
                    rotation: 90
                }

                Item {
                    anchors.fill: parent
                    clip: true

                    Rectangle {
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.rightMargin: -22
                        radius: 22
                        antialiasing: true
                        color: "#14171F"
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        anchors.topMargin: 10
                        anchors.bottomMargin: 10
                        spacing: 7

                        Repeater {
                            model: [
                                { label: "Power Off", svg: "M18.36 6.64 A9 9 0 1 1 5.64 6.64 M12 2 L12 12", command: ["systemctl", "poweroff"], accent: true },
                                { label: "Sleep", svg: "M21 12.79 A9 9 0 1 1 11.21 3 7 7 0 0 0 21 12.79 Z", command: ["systemctl", "suspend"], accent: false },
                                { label: "Restart", svg: "M23 4 L23 10 L17 10 M20.49 15 A9 9 0 1 1 18.37 5.64 L23 10", command: ["systemctl", "reboot"], accent: false }
                            ]
                            delegate: Rectangle {
                                id: powerActionItem
                                required property var modelData
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: 13
                                antialiasing: true
                                color: pItemMouse.containsMouse ? (powerActionItem.modelData.accent ? "#3D2026" : "#282E3B") : "#1D212B"

                                Row {
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.left: parent.left
                                    anchors.leftMargin: 12
                                    spacing: 10

                                    VectorIcon {
                                        anchors.verticalCenter: parent.verticalCenter
                                        iconSize: 17
                                        strokeColor: powerActionItem.modelData.accent && pItemMouse.containsMouse ? "#FF7B8B" : "#F5F7FA"
                                        svgPath: powerActionItem.modelData.svg
                                    }

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: powerActionItem.modelData.label
                                        color: powerActionItem.modelData.accent && pItemMouse.containsMouse ? "#FF8E9C" : "#F5F7FA"
                                        font.family: root.uiFont
                                        font.pixelSize: 13
                                        font.weight: Font.Medium
                                    }
                                }

                                MouseArea {
                                    id: pItemMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onEntered: powerCloseTimer.stop()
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
            }

            // Idle screen bottom-right always-dark Power Button
            Rectangle {
                id: powerBtn
                visible: win.isPrimary && !root.unlockOpen && opacity > 0.01
                z: 15
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.rightMargin: 24
                anchors.bottomMargin: 22
                width: 42
                height: 42
                radius: 21
                antialiasing: true
                opacity: root.powerMenuOpen ? 0 : win.enterProgress
                scale: root.powerMenuOpen ? 0.72 : 1.0
                Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                color: powerBtnMouse.containsMouse ? "#252B38" : "#14171F"
                border.width: 1
                border.color: "#28FFFFFF"

                VectorIcon {
                    anchors.centerIn: parent
                    iconSize: 18
                    strokeColor: "#F5F7FA"
                    svgPath: "M18.36 6.64 A9 9 0 1 1 5.64 6.64 M12 2 L12 12"
                }

                MouseArea {
                    id: powerBtnMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: !root.powerMenuOpen
                    cursorShape: Qt.PointingHandCursor
                    onEntered: {
                        root.powerBtnHovered = true;
                        powerCloseTimer.stop();
                        root.powerMenuOpen = true;
                    }
                    onExited: root.powerBtnHovered = false
                    onClicked: {
                        powerCloseTimer.stop();
                        root.powerMenuOpen = true;
                    }
                }
            }
        }
    }
}
