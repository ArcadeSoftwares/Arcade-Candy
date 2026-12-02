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
        "https://images.unsplash.com/photo-1506744038136-46273834b3fb?auto=format&fit=crop&w=2560&q=85",
        "https://images.unsplash.com/photo-1470071459604-3b5ec3a7fe05?auto=format&fit=crop&w=2560&q=85",
        "https://images.unsplash.com/photo-1441974231531-c6227db76b6e?auto=format&fit=crop&w=2560&q=85",
        "https://images.unsplash.com/photo-1511497584788-876760111969?auto=format&fit=crop&w=2560&q=85",
        "https://images.unsplash.com/photo-1464822759023-fed622ff2c3b?auto=format&fit=crop&w=2560&q=85",
        "https://images.unsplash.com/photo-1501785888041-af3ef285b470?auto=format&fit=crop&w=2560&q=85",
        "https://images.unsplash.com/photo-1472214103451-9374bd1c798e?auto=format&fit=crop&w=2560&q=85",
        "https://images.unsplash.com/photo-1433086966358-54859d0ed716?auto=format&fit=crop&w=2560&q=85"
    ]
    property string activeWallpaper: unsplashWallpapers[Math.floor(Math.random() * unsplashWallpapers.length)]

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

    // Scan installed Wayland & X11 desktop sessions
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

    // Real Apple-style frosted blur glass using direct cropped Image + MultiEffect
    component FrostedGlass: Item {
        id: glassRoot
        required property Item rootContainer
        required property string bgSource
        property real glassRadius: 24
        property color tintColor: Qt.rgba(1, 1, 1, 0.20)
        property color borderColor: Qt.rgba(1, 1, 1, 0.36)
        property real blurStrength: 0.72
        property real glassBrightness: 0.06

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
            blurMax: 48
            blur: glassRoot.blurStrength
            saturation: 0.08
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

    // Avatar badge: Arcade-OS logo for guest ("arcade"), user silhouette for other accounts
    component UserAvatar: Rectangle {
        id: avatarRoot
        property bool isGuest: true
        property real size: 34

        width: size
        height: size
        radius: size / 2
        color: isGuest ? "#E8FFFFFF" : "#D8FFFFFF"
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

        Canvas {
            anchors.fill: parent
            visible: !avatarRoot.isGuest || arcadeLogoImg.status !== Image.Ready
            property bool guestMode: avatarRoot.isGuest
            onGuestModeChanged: requestPaint()
            onPaint: {
                var ctx = getContext("2d");
                ctx.clearRect(0, 0, width, height);
                var cx = width / 2;
                var s = width;

                if (guestMode) {
                    ctx.strokeStyle = "#1E293B";
                    ctx.fillStyle = "#1E293B";
                    ctx.lineWidth = Math.max(1.8, s * 0.075);
                    ctx.lineCap = "round";
                    ctx.lineJoin = "round";

                    ctx.beginPath();
                    ctx.moveTo(cx, s * 0.22);
                    ctx.lineTo(s * 0.72, s * 0.76);
                    ctx.moveTo(cx, s * 0.22);
                    ctx.lineTo(s * 0.28, s * 0.76);
                    ctx.stroke();

                    ctx.beginPath();
                    ctx.moveTo(s * 0.37, s * 0.59);
                    ctx.lineTo(s * 0.63, s * 0.59);
                    ctx.stroke();

                    ctx.fillStyle = "#00B8D4";
                    ctx.beginPath();
                    ctx.arc(cx, s * 0.43, Math.max(2.0, s * 0.065), 0, Math.PI * 2);
                    ctx.fill();
                } else {
                    ctx.fillStyle = "#4B5563";
                    ctx.beginPath();
                    ctx.arc(cx, s * 0.38, s * 0.16, 0, Math.PI * 2);
                    ctx.fill();
                    ctx.beginPath();
                    ctx.arc(cx, s * 0.85, s * 0.30, Math.PI * 1.15, Math.PI * 1.85);
                    ctx.fill();
                }
            }
        }
    }

    // Reusable macOS-style circular bottom action button with label below
    component MacActionBtn: Column {
        id: actionBtnRoot
        required property Item rootContainer
        required property string bgSource
        required property string label
        required property string iconType // "power", "restart", "switch", "cancel"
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
                blurStrength: 0.72
                tintColor: actionMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.32) : Qt.rgba(1, 1, 1, 0.20)
                borderColor: Qt.rgba(1, 1, 1, 0.38)
            }

            Canvas {
                anchors.centerIn: parent
                width: 20
                height: 20
                onPaint: {
                    var ctx = getContext("2d");
                    ctx.clearRect(0, 0, width, height);
                    ctx.strokeStyle = "#F2FFFFFF";
                    ctx.fillStyle = "#F2FFFFFF";
                    ctx.lineWidth = 1.6;
                    ctx.lineCap = "round";
                    ctx.lineJoin = "round";

                    if (actionBtnRoot.iconType === "power") {
                        ctx.beginPath();
                        ctx.arc(10, 10.5, 5.5, -Math.PI * 0.28, Math.PI * 1.28);
                        ctx.stroke();
                        ctx.beginPath();
                        ctx.moveTo(10, 3.5);
                        ctx.lineTo(10, 9.5);
                        ctx.stroke();
                    } else if (actionBtnRoot.iconType === "restart") {
                        ctx.beginPath();
                        ctx.arc(10, 10, 5.5, -Math.PI * 0.65, Math.PI * 0.95);
                        ctx.stroke();
                        ctx.beginPath();
                        ctx.moveTo(10, 2.5);
                        ctx.lineTo(7, 5);
                        ctx.lineTo(10.5, 6.5);
                        ctx.closePath();
                        ctx.fill();
                    } else if (actionBtnRoot.iconType === "switch") {
                        // Two-person / switch session icon
                        ctx.beginPath();
                        ctx.arc(8, 7.5, 2.6, 0, Math.PI * 2);
                        ctx.stroke();
                        ctx.beginPath();
                        ctx.arc(8, 16, 4.6, Math.PI * 1.15, Math.PI * 1.85);
                        ctx.stroke();
                        ctx.beginPath();
                        ctx.arc(13.5, 8.5, 2.0, 0, Math.PI * 2);
                        ctx.stroke();
                        ctx.beginPath();
                        ctx.arc(13.5, 16, 3.6, Math.PI * 1.2, Math.PI * 1.8);
                        ctx.stroke();
                    } else if (actionBtnRoot.iconType === "cancel") {
                        ctx.beginPath();
                        ctx.moveTo(5.5, 5.5); ctx.lineTo(14.5, 14.5);
                        ctx.moveTo(14.5, 5.5); ctx.lineTo(5.5, 14.5);
                        ctx.stroke();
                    }
                }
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
            color: "#EEFFFFFF"
            font.family: root.uiFont
            font.pixelSize: 11
            font.weight: Font.Medium
            style: Text.Raised
            styleColor: "#40000000"
        }
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win
            required property var modelData
            readonly property bool isPrimary: modelData === Quickshell.screens[0]
            readonly property string currentBgUrl: unsplashBg.status === Image.Ready ? root.activeWallpaper : root.fallbackWallpaper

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

            // Fullscreen wallpaper layer with smooth macOS-style blur on password / session screens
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
                    blurMax: 48
                    blur: root.unlockOpen ? 0.60 : 0.0
                    brightness: root.unlockOpen ? -0.05 : 0.0
                    Behavior on blur { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }
                    Behavior on brightness { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }
                }

                Rectangle {
                    anchors.fill: parent
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: "#38000000" }
                        GradientStop { position: 0.35; color: "#10000000" }
                        GradientStop { position: 0.72; color: "#14000000" }
                        GradientStop { position: 1.0; color: "#44000000" }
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

            // Top-right real system status icons (Bluetooth, Wi-Fi / Ethernet, Volume, Battery)
            Row {
                visible: win.isPrimary
                anchors.top: parent.top
                anchors.right: parent.right
                anchors.topMargin: 18
                anchors.rightMargin: 24
                spacing: 14
                opacity: win.enterProgress

                Canvas {
                    visible: root.btPowered
                    width: 14; height: 16
                    anchors.verticalCenter: parent.verticalCenter
                    onPaint: {
                        var ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);
                        ctx.strokeStyle = "#E6FFFFFF";
                        ctx.lineWidth = 1.4;
                        ctx.lineCap = "round";
                        ctx.lineJoin = "round";
                        ctx.beginPath();
                        ctx.moveTo(7, 2); ctx.lineTo(7, 14);
                        ctx.moveTo(7, 2); ctx.lineTo(11, 5); ctx.lineTo(3, 11);
                        ctx.moveTo(3, 5); ctx.lineTo(11, 11); ctx.lineTo(7, 14);
                        ctx.stroke();
                    }
                }

                Canvas {
                    visible: root.wifiConnected
                    width: 18; height: 16
                    anchors.verticalCenter: parent.verticalCenter
                    onPaint: {
                        var ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);
                        ctx.strokeStyle = "#E6FFFFFF";
                        ctx.fillStyle = "#E6FFFFFF";
                        ctx.lineWidth = 1.5;
                        ctx.lineCap = "round";
                        ctx.beginPath();
                        ctx.arc(9, 13, 1.3, 0, Math.PI * 2);
                        ctx.fill();
                        ctx.beginPath();
                        ctx.arc(9, 13, 4.5, Math.PI * 1.25, Math.PI * 1.75);
                        ctx.stroke();
                        ctx.beginPath();
                        ctx.arc(9, 13, 8.0, Math.PI * 1.22, Math.PI * 1.78);
                        ctx.stroke();
                    }
                }

                Canvas {
                    visible: !root.wifiConnected && root.ethConnected
                    width: 16; height: 16
                    anchors.verticalCenter: parent.verticalCenter
                    onPaint: {
                        var ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);
                        ctx.strokeStyle = "#E6FFFFFF";
                        ctx.lineWidth = 1.4;
                        ctx.strokeRect(2, 3, 12, 9);
                        ctx.beginPath();
                        ctx.moveTo(5, 12); ctx.lineTo(5, 14);
                        ctx.moveTo(11, 12); ctx.lineTo(11, 14);
                        ctx.moveTo(3, 14); ctx.lineTo(13, 14);
                        ctx.stroke();
                    }
                }

                Canvas {
                    visible: root.hasAudioSink
                    width: 18; height: 16
                    anchors.verticalCenter: parent.verticalCenter
                    property bool muted: root.audioMuted
                    onMutedChanged: requestPaint()
                    onPaint: {
                        var ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);
                        ctx.fillStyle = "#E6FFFFFF";
                        ctx.strokeStyle = "#E6FFFFFF";
                        ctx.lineWidth = 1.4;
                        ctx.lineCap = "round";
                        ctx.beginPath();
                        ctx.moveTo(2, 6); ctx.lineTo(5, 6); ctx.lineTo(9, 3);
                        ctx.lineTo(9, 13); ctx.lineTo(5, 10); ctx.lineTo(2, 10);
                        ctx.closePath();
                        ctx.fill();
                        if (muted) {
                            ctx.beginPath();
                            ctx.moveTo(12, 5); ctx.lineTo(16, 11);
                            ctx.moveTo(16, 5); ctx.lineTo(12, 11);
                            ctx.stroke();
                        } else {
                            ctx.beginPath();
                            ctx.arc(9.5, 8, 3.2, -0.7, 0.7);
                            ctx.stroke();
                            ctx.beginPath();
                            ctx.arc(9.5, 8, 5.6, -0.7, 0.7);
                            ctx.stroke();
                        }
                    }
                }

                Item {
                    visible: root.hasBattery
                    width: 26; height: 14
                    anchors.verticalCenter: parent.verticalCenter
                    Rectangle {
                        x: 0; y: 1; width: 22; height: 12; radius: 3
                        color: "transparent"
                        border.width: 1.3
                        border.color: "#E6FFFFFF"
                        Rectangle {
                            x: 2; y: 2; height: 8; radius: 1.5
                            width: Math.max(2, 18 * Math.min(100, root.batteryPercent) / 100)
                            color: "#E6FFFFFF"
                        }
                    }
                    Rectangle {
                        x: 23; y: 4; width: 2; height: 6; radius: 1
                        color: "#CCFFFFFF"
                    }
                }
            }

            // Top-center large modern clock & date (hidden in fullscreen session picker for clean macOS feel)
            Column {
                id: clockBlock
                anchors.top: parent.top
                anchors.topMargin: Math.max(46, win.height * 0.075)
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 2
                opacity: root.sessionPickerOpen ? 0 : win.enterProgress
                visible: opacity > 0.01
                transform: Translate { y: (1 - win.enterProgress) * -14 }

                Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Qt.formatTime(clock.date, "hh:mm")
                    color: "#FFFFFF"
                    font.family: root.uiFont
                    font.pixelSize: Math.min(148, Math.max(96, win.height * 0.165))
                    font.weight: Font.DemiBold
                    font.letterSpacing: -4
                    style: Text.Raised
                    styleColor: "#38000000"
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Qt.formatDate(clock.date, "dddd, MMMM d")
                    color: "#F2FFFFFF"
                    font.family: root.uiFont
                    font.pixelSize: Math.min(25, Math.max(18, win.height * 0.026))
                    font.weight: Font.Medium
                    style: Text.Raised
                    styleColor: "#38000000"
                }
            }

            // 1. CENTER PASSWORD ENTRY VIEW
            Column {
                id: centerPasswordArea
                visible: win.isPrimary && opacity > 0.01
                opacity: (root.unlockOpen && !root.sessionPickerOpen) ? win.enterProgress : 0
                scale: (root.unlockOpen && !root.sessionPickerOpen) ? 1.0 : 0.95
                width: 420
                anchors.centerIn: parent
                anchors.verticalCenterOffset: 32
                spacing: 16
                z: 15

                Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
                Behavior on scale { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }

                property real shakeT: 1
                readonly property real shakeX: 16 * Math.exp(-4 * shakeT) * Math.sin(shakeT * 7 * Math.PI)
                transform: Translate {
                    x: centerPasswordArea.shakeX
                    y: (root.unlockOpen && !root.sessionPickerOpen) ? 0 : 14
                    Behavior on y { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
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
                                styleColor: "#38000000"
                            }
                            Text {
                                text: root.selectedSessionName
                                color: "#CCFFFFFF"
                                font.family: root.uiFont
                                font.pixelSize: 11
                                font.weight: Font.Normal
                                style: Text.Raised
                                styleColor: "#38000000"
                            }
                        }

                        Canvas {
                            width: 12; height: 12
                            anchors.verticalCenter: parent.verticalCenter
                            onPaint: {
                                var ctx = getContext("2d");
                                ctx.clearRect(0, 0, width, height);
                                ctx.strokeStyle = "#E6FFFFFF";
                                ctx.lineWidth = 1.8;
                                ctx.lineCap = "round";
                                ctx.lineJoin = "round";
                                ctx.beginPath();
                                ctx.moveTo(2, 4); ctx.lineTo(6, 8); ctx.lineTo(10, 4);
                                ctx.stroke();
                            }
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
                    styleColor: "#38000000"
                }

                // Centered frosted password pill with '>' button floating neatly to its right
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
                        blurStrength: 0.72
                        tintColor: root.errorText.length > 0 ? Qt.rgba(0.85, 0.22, 0.26, 0.28) : Qt.rgba(1, 1, 1, 0.18)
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
                                placeholderTextColor: "#B0FFFFFF"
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

                            // Crisp eye / eye-off toggle icon
                            Item {
                                Layout.preferredWidth: 28
                                Layout.preferredHeight: 28

                                Canvas {
                                    anchors.centerIn: parent
                                    width: 22
                                    height: 16
                                    property bool revealed: root.showPassword
                                    onRevealedChanged: requestPaint()
                                    onPaint: {
                                        var ctx = getContext("2d");
                                        ctx.clearRect(0, 0, width, height);
                                        ctx.strokeStyle = "#F0FFFFFF";
                                        ctx.fillStyle = "#F0FFFFFF";
                                        ctx.lineWidth = 1.6;
                                        ctx.lineCap = "round";
                                        ctx.lineJoin = "round";

                                        ctx.beginPath();
                                        ctx.moveTo(2, 8);
                                        ctx.bezierCurveTo(6, 2.5, 16, 2.5, 20, 8);
                                        ctx.bezierCurveTo(16, 13.5, 6, 13.5, 2, 8);
                                        ctx.stroke();

                                        ctx.beginPath();
                                        ctx.arc(11, 8, 2.4, 0, Math.PI * 2);
                                        ctx.fill();

                                        if (revealed) {
                                            ctx.beginPath();
                                            ctx.moveTo(4, 13.5);
                                            ctx.lineTo(18, 2.5);
                                            ctx.stroke();
                                        }
                                    }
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
                            blurStrength: 0.72
                            tintColor: submitMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.30) : Qt.rgba(1, 1, 1, 0.20)
                            borderColor: Qt.rgba(1, 1, 1, 0.40)
                        }

                        Canvas {
                            anchors.centerIn: parent
                            width: 14; height: 14
                            visible: !root.busy
                            onPaint: {
                                var ctx = getContext("2d");
                                ctx.clearRect(0, 0, width, height);
                                ctx.strokeStyle = "#FFFFFF";
                                ctx.lineWidth = 1.8;
                                ctx.lineCap = "round";
                                ctx.lineJoin = "round";
                                ctx.beginPath();
                                ctx.moveTo(4, 2); ctx.lineTo(10, 7); ctx.lineTo(4, 12);
                                ctx.stroke();
                            }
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

                // Centered status / error message directly under the password pill
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    visible: root.errorText.length > 0 || root.busy
                    text: root.errorText.length > 0 ? root.errorText : "Signing in…"
                    color: root.errorText.length > 0 ? "#FFD2D2" : "#E6FFFFFF"
                    font.family: root.uiFont
                    font.pixelSize: 13
                    font.weight: Font.Medium
                    style: Text.Raised
                    styleColor: "#38000000"
                }
            }

            // Bottom macOS-style Action Row on Password Screen (Shut Down, Restart, Switch Session, Cancel)
            Row {
                visible: win.isPrimary && opacity > 0.01
                opacity: (root.unlockOpen && !root.sessionPickerOpen) ? win.enterProgress : 0
                scale: (root.unlockOpen && !root.sessionPickerOpen) ? 1.0 : 0.94
                anchors.bottom: parent.bottom
                anchors.bottomMargin: Math.max(28, win.height * 0.045)
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 32
                z: 15

                Behavior on opacity { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                Behavior on scale { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }

                MacActionBtn {
                    rootContainer: win.contentItem
                    bgSource: win.currentBgUrl
                    label: "Shut Down"
                    iconType: "power"
                    onClicked: {
                        powerProc.command = ["systemctl", "poweroff"];
                        powerProc.running = true;
                    }
                }

                MacActionBtn {
                    rootContainer: win.contentItem
                    bgSource: win.currentBgUrl
                    label: "Restart"
                    iconType: "restart"
                    onClicked: {
                        powerProc.command = ["systemctl", "reboot"];
                        powerProc.running = true;
                    }
                }

                MacActionBtn {
                    rootContainer: win.contentItem
                    bgSource: win.currentBgUrl
                    label: "Switch Session"
                    iconType: "switch"
                    onClicked: {
                        root.newSessionMode = false;
                        root.sessionPickerOpen = true;
                    }
                }

                MacActionBtn {
                    rootContainer: win.contentItem
                    bgSource: win.currentBgUrl
                    label: "Cancel"
                    iconType: "cancel"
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

                Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
                Behavior on scale { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }

                Column {
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: -20
                    spacing: 28

                    // Horizontal row of circular user avatars + '+' New Session circle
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
                                        border.color: "#E6FFFFFF"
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
                                        styleColor: "#38000000"
                                    }
                                    Text {
                                        visible: pickerUserCol.isGuest
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: pickerUserCol.modelData
                                        color: "#BBFFFFFF"
                                        font.family: root.uiFont
                                        font.pixelSize: 11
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
                                    blurStrength: 0.72
                                    tintColor: newSessMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.30) : Qt.rgba(1, 1, 1, 0.18)
                                    borderColor: root.newSessionMode ? "#E6FFFFFF" : Qt.rgba(1, 1, 1, 0.42)
                                    scale: newSessMouse.containsMouse ? 1.05 : 1.0
                                    Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                                }

                                Canvas {
                                    anchors.centerIn: parent
                                    width: 28
                                    height: 28
                                    onPaint: {
                                        var ctx = getContext("2d");
                                        ctx.clearRect(0, 0, width, height);
                                        ctx.strokeStyle = "#F2FFFFFF";
                                        ctx.lineWidth = 2.2;
                                        ctx.lineCap = "round";
                                        ctx.beginPath();
                                        ctx.moveTo(14, 4); ctx.lineTo(14, 24);
                                        ctx.moveTo(4, 14); ctx.lineTo(24, 14);
                                        ctx.stroke();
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
                                styleColor: "#38000000"
                            }
                        }
                    }

                    // Inline New Session username input (when '+' circle is clicked)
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
                            blurStrength: 0.72
                            tintColor: Qt.rgba(1, 1, 1, 0.18)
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
                                Text {
                                    anchors.centerIn: parent
                                    text: "→"
                                    color: "#FFFFFF"
                                    font.pixelSize: 14
                                    font.weight: Font.DemiBold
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

                    // Available Desktop Sessions selector (e.g., Arcade Crystal / any installed .desktop session)
                    Column {
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 8

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "Desktop Session"
                            color: "#CCFFFFFF"
                            font.family: root.uiFont
                            font.pixelSize: 12
                            font.weight: Font.Medium
                            style: Text.Raised
                            styleColor: "#38000000"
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
                                        blurStrength: 0.70
                                        tintColor: sessItem.active ? Qt.rgba(1, 1, 1, 0.34) : Qt.rgba(1, 1, 1, 0.14)
                                        borderColor: sessItem.active ? "#E6FFFFFF" : Qt.rgba(1, 1, 1, 0.28)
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

                // Bottom macOS-style Action Row on Session Picker (Shut Down, Restart, Back)
                Row {
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: Math.max(28, win.height * 0.045)
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 36

                    MacActionBtn {
                        rootContainer: win.contentItem
                        bgSource: win.currentBgUrl
                        label: "Shut Down"
                        iconType: "power"
                        onClicked: {
                            powerProc.command = ["systemctl", "poweroff"];
                            powerProc.running = true;
                        }
                    }

                    MacActionBtn {
                        rootContainer: win.contentItem
                        bgSource: win.currentBgUrl
                        label: "Restart"
                        iconType: "restart"
                        onClicked: {
                            powerProc.command = ["systemctl", "reboot"];
                            powerProc.running = true;
                        }
                    }

                    MacActionBtn {
                        rootContainer: win.contentItem
                        bgSource: win.currentBgUrl
                        label: "Back"
                        iconType: "cancel"
                        onClicked: {
                            root.newSessionMode = false;
                            root.sessionPickerOpen = false;
                        }
                    }
                }
            }

            // 3. IDLE BOTTOM-CENTER FROSTED USER PILL
            Column {
                id: idleBottomArea
                visible: win.isPrimary && opacity > 0.01
                opacity: root.unlockOpen ? 0 : win.enterProgress
                scale: root.unlockOpen ? 0.94 : 1.0
                anchors.bottom: parent.bottom
                anchors.bottomMargin: Math.max(34, win.height * 0.055)
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 12

                Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
                Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }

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
                        blurStrength: 0.74
                        tintColor: userPillMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.28) : Qt.rgba(1, 1, 1, 0.20)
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
                            styleColor: "#28000000"
                        }

                        Canvas {
                            width: 12; height: 12
                            anchors.verticalCenter: parent.verticalCenter
                            onPaint: {
                                var ctx = getContext("2d");
                                ctx.clearRect(0, 0, width, height);
                                ctx.strokeStyle = "#E6FFFFFF";
                                ctx.lineWidth = 1.6;
                                ctx.lineCap = "round";
                                ctx.lineJoin = "round";
                                ctx.beginPath();
                                ctx.moveTo(2, 4); ctx.lineTo(6, 8); ctx.lineTo(10, 4);
                                ctx.stroke();
                            }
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
                        color: "#E6FFFFFF"
                        font.family: root.uiFont
                        font.pixelSize: 12
                        font.weight: Font.Normal
                        style: Text.Raised
                        styleColor: "#40000000"
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: root.passwordless ? "Guest" : "Password"
                        color: "#CCFFFFFF"
                        font.family: root.uiFont
                        font.pixelSize: 11
                        font.weight: Font.Medium
                        style: Text.Raised
                        styleColor: "#40000000"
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
                    blurStrength: 0.78
                    glassBrightness: -0.10
                    tintColor: Qt.rgba(0.10, 0.12, 0.16, 0.60)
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
                    blurStrength: 0.74
                    tintColor: powerBtnMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.30) : Qt.rgba(1, 1, 1, 0.20)
                    borderColor: Qt.rgba(1, 1, 1, 0.38)
                }

                Canvas {
                    anchors.centerIn: parent
                    width: 18
                    height: 18
                    onPaint: {
                        var ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);
                        ctx.strokeStyle = "#E6FFFFFF";
                        ctx.lineWidth = 1.6;
                        ctx.lineCap = "round";
                        ctx.beginPath();
                        ctx.arc(9, 9.5, 5.5, -Math.PI * 0.28, Math.PI * 1.28);
                        ctx.stroke();
                        ctx.beginPath();
                        ctx.moveTo(9, 2.5);
                        ctx.lineTo(9, 8.5);
                        ctx.stroke();
                    }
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
