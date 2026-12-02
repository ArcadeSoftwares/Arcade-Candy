pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pam
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower

ShellRoot {
    id: root

    readonly property string username: Quickshell.env("USER") || "arcade"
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
    property string activeWallpaper: unsplashWallpapers[0].url
    property string activeCredit: unsplashWallpapers[0].credit

    readonly property string uiFont: {
        const installed = Qt.fontFamilies();
        for (const f of ["SF Pro Display", "SF Pro Rounded", "Inter", "Plus Jakarta Sans", "Noto Sans"]) {
            if (installed.indexOf(f) >= 0)
                return f;
        }
        return "sans-serif";
    }

    property bool unlocking: false
    property bool unlockOpen: false
    property bool showPassword: false
    property string statusText: ""
    property string pendingPassword: ""
    property var primaryPasswordField: null

    // Real system status properties
    property bool wifiConnected: false
    property bool ethConnected: false
    property bool btPowered: false

    readonly property bool isGuestUser: username.trim() === "arcade"
    readonly property bool hasBattery: UPower.displayDevice.ready && UPower.displayDevice.isPresent
    readonly property int batteryPercent: hasBattery ? Math.round(UPower.displayDevice.percentage) : 0

    // Pick playing MPRIS player first, otherwise paused player
    readonly property MprisPlayer activePlayer: {
        const players = Mpris.players.values;
        if (!players || players.length === 0)
            return null;
        for (let i = 0; i < players.length; i++) {
            if (players[i] && players[i].playbackState === MprisPlaybackState.Playing)
                return players[i];
        }
        for (let i = 0; i < players.length; i++) {
            if (players[i] && players[i].playbackState === MprisPlaybackState.Paused)
                return players[i];
        }
        return null;
    }
    readonly property bool hasActiveMedia: activePlayer !== null

    // PipeWire default audio sink for lockscreen media volume control
    readonly property PwNode audioSink: Pipewire.defaultAudioSink
    readonly property bool hasAudioSink: audioSink !== null && (audioSink?.ready ?? false)
    readonly property real sinkVolume: audioSink?.audio?.volume ?? 0.5
    readonly property bool sinkMuted: audioSink?.audio?.muted ?? false

    PwObjectTracker {
        objects: [root.audioSink]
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

    signal authFailed()

    function pickRandomWallpaper() {
        const idx = Math.floor(Math.random() * unsplashWallpapers.length);
        activeWallpaper = unsplashWallpapers[idx].url;
        activeCredit = unsplashWallpapers[idx].credit;
    }

    function formatDuration(seconds) {
        if (!isFinite(seconds) || seconds < 0)
            return "0:00";
        const total = Math.floor(seconds);
        const mins = Math.floor(total / 60);
        const secs = total % 60;
        return mins + ":" + (secs < 10 ? "0" : "") + secs;
    }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    PamContext {
        id: pam
        user: root.username
        config: "arcade-lock"
    }

    Timer {
        id: unlockTimer
        interval: 280
        onTriggered: {
            lock.locked = false;
            root.unlocking = false;
            root.unlockOpen = false;
            root.statusText = "";
        }
    }

    // Crisp HiDPI SVG icon component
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

    WlSessionLock {
        id: lock
        locked: false

        surface: Component {
            WlSessionLockSurface {
                id: lockSurface
                color: "#0E1318"

                readonly property bool isPrimary: lockSurface.screen === Quickshell.screens[0]

                Item {
                    id: scene
                    anchors.fill: parent
                    readonly property string currentBgUrl: unsplashBg.status === Image.Ready ? root.activeWallpaper : root.fallbackWallpaper
                    readonly property string currentCredit: unsplashBg.status === Image.Ready ? root.activeCredit : "Arcade Crystal · Local Wallpaper"
                    property real enterProgress: 0
                    property real swipeStartY: 0
                    property real mediaPos: root.activePlayer ? root.activePlayer.position : 0

                    Component.onCompleted: lockIn.start()

                    // Smoothly poll active MPRIS position while playing
                    FrameAnimation {
                        running: !root.unlocking && (root.activePlayer?.isPlaying ?? false)
                        onTriggered: {
                            if (root.activePlayer)
                                scene.mediaPos = root.activePlayer.position;
                        }
                    }

                    Connections {
                        target: root
                        function onActivePlayerChanged() {
                            scene.mediaPos = root.activePlayer ? root.activePlayer.position : 0;
                        }
                        function onUnlockingChanged() {
                            if (root.unlocking)
                                scene.enterProgress = 0;
                        }
                        function onAuthFailed() {
                            shakeAnim.restart();
                        }
                        function onUnlockOpenChanged() {
                            if (root.unlockOpen && lockSurface.isPrimary)
                                passwordField.forceActiveFocus();
                            else if (!root.unlockOpen && lockSurface.isPrimary)
                                keyCatcher.forceActiveFocus();
                        }
                    }

                    Behavior on enterProgress {
                        NumberAnimation { duration: 280; easing.type: Easing.InOutCubic }
                    }

                    NumberAnimation {
                        id: lockIn
                        target: scene
                        property: "enterProgress"
                        from: 0
                        to: 1
                        duration: 380
                        easing.type: Easing.OutCubic
                    }

                    // Fullscreen background layer (Unsplash random + local fallback, blurs when password prompt opens)
                    Item {
                        id: bgLayer
                        anchors.fill: parent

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
                                Behavior on opacity { NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }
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
                            blur: root.unlockOpen ? 0.56 : 0.0
                            brightness: root.unlockOpen ? -0.05 : 0.0
                            Behavior on blur { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
                            Behavior on brightness { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
                        }

                        Rectangle {
                            anchors.fill: parent
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: "#42000000" }
                                GradientStop { position: 0.35; color: "#14000000" }
                                GradientStop { position: 0.72; color: "#1C000000" }
                                GradientStop { position: 1.0; color: "#52000000" }
                            }
                        }
                    }

                    // Key/click/swipe catcher to open password prompt
                    Item {
                        id: keyCatcher
                        anchors.fill: parent
                        focus: lockSurface.isPrimary && !root.unlockOpen

                        Keys.onPressed: event => {
                            if (!lockSurface.isPrimary || pam.active || root.unlocking) return;
                            if (event.key === Qt.Key_Escape) return;
                            root.unlockOpen = true;
                            if (event.text && event.text.length > 0 && event.key !== Qt.Key_Return && event.key !== Qt.Key_Enter) {
                                passwordField.text += event.text;
                            }
                            passwordField.forceActiveFocus();
                            event.accepted = true;
                        }

                        MouseArea {
                            anchors.fill: parent
                            onPressed: mouse => { scene.swipeStartY = mouse.y; }
                            onReleased: mouse => {
                                if (!lockSurface.isPrimary) return;
                                if (scene.swipeStartY - mouse.y > 40)
                                    root.unlockOpen = true;
                            }
                            onClicked: {
                                if (lockSurface.isPrimary && !root.unlockOpen)
                                    root.unlockOpen = true;
                            }
                        }
                    }

                    // Top-right real system status icons (Bluetooth, Wi-Fi / Ethernet, Volume, Battery)
                    Row {
                        visible: lockSurface.isPrimary
                        anchors.top: parent.top
                        anchors.right: parent.right
                        anchors.topMargin: 18
                        anchors.rightMargin: 24
                        spacing: 14
                        opacity: scene.enterProgress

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
                            property bool muted: root.sinkMuted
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

                    // Top-center large modern clock & date
                    Column {
                        anchors.top: parent.top
                        anchors.topMargin: Math.max(46, scene.height * 0.075)
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 2
                        opacity: scene.enterProgress
                        transform: Translate { y: (1 - scene.enterProgress) * -14 }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: Qt.formatTime(clock.date, "hh:mm")
                            color: "#FFFFFF"
                            font.family: root.uiFont
                            font.pixelSize: Math.min(148, Math.max(96, scene.height * 0.165))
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
                            font.pixelSize: Math.min(25, Math.max(18, scene.height * 0.026))
                            font.weight: Font.Medium
                            style: Text.Raised
                            styleColor: "#38000000"
                        }
                    }

                    // CENTER PASSWORD ENTRY VIEW (smooth macOS fade + scale transition)
                    Column {
                        id: centerPasswordArea
                        visible: lockSurface.isPrimary && opacity > 0.01
                        opacity: root.unlockOpen ? scene.enterProgress : 0
                        scale: root.unlockOpen ? 1.0 : 0.95
                        anchors.centerIn: parent
                        anchors.verticalCenterOffset: 24
                        spacing: 16

                        Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
                        Behavior on scale { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }

                        property real shakeT: 1
                        readonly property real shakeX: 16 * Math.exp(-4 * shakeT) * Math.sin(shakeT * 7 * Math.PI)
                        transform: Translate {
                            x: centerPasswordArea.shakeX
                            y: root.unlockOpen ? 0 : 18
                            Behavior on y { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                        }

                        NumberAnimation {
                            id: shakeAnim
                            target: centerPasswordArea
                            property: "shakeT"
                            from: 0
                            to: 1
                            duration: 500
                        }

                        Row {
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: 12

                            UserAvatar {
                                size: 52
                                isGuest: root.isGuestUser
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: root.username
                                color: "#FFFFFF"
                                font.family: root.uiFont
                                font.pixelSize: 19
                                font.weight: Font.Medium
                                style: Text.Raised
                                styleColor: "#38000000"
                            }
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "Enter password"
                            color: "#FFFFFF"
                            font.family: root.uiFont
                            font.pixelSize: 20
                            font.weight: Font.Normal
                            style: Text.Raised
                            styleColor: "#38000000"
                        }

                        Item {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 280
                            height: 46

                            FrostedGlass {
                                id: passPillBox
                                anchors.fill: parent
                                rootContainer: scene
                                bgSource: scene.currentBgUrl
                                glassRadius: 23
                                tintColor: root.statusText.length > 0 && !pam.active ? Qt.rgba(0.82, 0.18, 0.22, 0.48) : Qt.rgba(0.08, 0.10, 0.15, 0.42)
                                borderColor: root.statusText.length > 0 && !pam.active ? "#EEFF6B6B" : "#E6FFFFFF"

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 18
                                    anchors.rightMargin: 12
                                    spacing: 8

                                    TextField {
                                        id: passwordField
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        echoMode: root.showPassword ? TextInput.Normal : TextInput.Password
                                        enabled: !pam.active && !root.unlocking
                                        placeholderText: ""
                                        color: root.showPassword ? "#FFFFFF" : "transparent"
                                        cursorVisible: root.showPassword || text.length === 0
                                        selectionColor: "#66FFFFFF"
                                        selectedTextColor: "transparent"
                                        font.family: root.uiFont
                                        font.pixelSize: 15
                                        background: Item {}
                                        onTextEdited: root.statusText = ""
                                        onAccepted: {
                                            if (text.length === 0 || pam.active || root.unlocking)
                                                return;
                                            root.pendingPassword = text;
                                            root.statusText = "Checking password…";
                                            pam.start();
                                        }
                                        Keys.onEscapePressed: {
                                            text = "";
                                            root.statusText = "";
                                            root.unlockOpen = false;
                                        }
                                        Component.onCompleted: {
                                            if (lockSurface.isPrimary)
                                                root.primaryPasswordField = passwordField;
                                        }

                                        Row {
                                            anchors.verticalCenter: parent.verticalCenter
                                            anchors.left: parent.left
                                            spacing: 7
                                            visible: !root.showPassword && passwordField.text.length > 0

                                            Repeater {
                                                model: Math.min(passwordField.text.length, 16)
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

                            Item {
                                anchors.left: passPillBox.right
                                anchors.leftMargin: 12
                                anchors.verticalCenter: passPillBox.verticalCenter
                                width: 46
                                height: 46

                                FrostedGlass {
                                    anchors.fill: parent
                                    rootContainer: scene
                                    bgSource: scene.currentBgUrl
                                    glassRadius: 23
                                    tintColor: lockSubmitMouse.containsMouse ? Qt.rgba(0.12, 0.14, 0.20, 0.54) : Qt.rgba(0.08, 0.10, 0.14, 0.40)
                                    borderColor: Qt.rgba(1, 1, 1, 0.42)
                                }

                                SvgIcon {
                                    anchors.centerIn: parent
                                    visible: !pam.active
                                    iconSize: 18
                                    strokeColor: "#F5FFFFFF"
                                    svgPath: "<polyline points='9 18 15 12 9 6'/>"
                                }

                                Text {
                                    anchors.centerIn: parent
                                    visible: pam.active
                                    text: "…"
                                    color: "#FFFFFF"
                                    font.pixelSize: 16
                                    font.weight: Font.DemiBold
                                }

                                MouseArea {
                                    id: lockSubmitMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    enabled: !pam.active && !root.unlocking
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: passwordField.accepted()
                                }
                            }
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            visible: root.statusText.length > 0
                            text: root.statusText
                            color: pam.messageIsError ? "#FFD2D2" : "#E6FFFFFF"
                            font.family: root.uiFont
                            font.pixelSize: 13
                            font.weight: Font.Medium
                            style: Text.Raised
                            styleColor: "#40000000"
                        }
                    }

                    // Bottom-center frosted Cancel pill (when password prompt is open)
                    Item {
                        visible: lockSurface.isPrimary && opacity > 0.01
                        opacity: root.unlockOpen ? scene.enterProgress : 0
                        scale: root.unlockOpen ? 1.0 : 0.92
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: Math.max(30, scene.height * 0.045)
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 112
                        height: 44

                        Behavior on opacity { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                        Behavior on scale { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }

                        FrostedGlass {
                            anchors.fill: parent
                            rootContainer: scene
                            bgSource: scene.currentBgUrl
                            glassRadius: 22
                            tintColor: cancelMouse.containsMouse ? Qt.rgba(0.12, 0.14, 0.20, 0.54) : Qt.rgba(0.08, 0.10, 0.14, 0.40)
                            borderColor: Qt.rgba(1, 1, 1, 0.40)
                        }

                        Text {
                            anchors.centerIn: parent
                            text: "Cancel"
                            color: "#FFFFFF"
                            font.family: root.uiFont
                            font.pixelSize: 14
                            font.weight: Font.Medium
                            style: Text.Raised
                            styleColor: "#30000000"
                        }

                        MouseArea {
                            id: cancelMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                passwordField.text = "";
                                root.statusText = "";
                                root.unlockOpen = false;
                            }
                        }
                    }

                    // Bottom stack: macOS-style Media Control Pill (when playing/paused) + User Unlock Pill
                    Column {
                        id: bottomStack
                        visible: lockSurface.isPrimary && opacity > 0.01
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: Math.max(34, scene.height * 0.055)
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 16
                        opacity: root.unlockOpen ? 0 : scene.enterProgress
                        scale: root.unlockOpen ? 0.94 : 1.0

                        Behavior on opacity { NumberAnimation { duration: 280; easing.type: Easing.InOutCubic } }
                        Behavior on scale { NumberAnimation { duration: 280; easing.type: Easing.InOutCubic } }

                        transform: Translate {
                            y: root.unlockOpen ? -scene.height * 0.22 : (1 - scene.enterProgress) * 16
                            Behavior on y { NumberAnimation { duration: 360; easing.type: Easing.InOutCubic } }
                        }

                        // macOS-style Thin-Blur Media Control Pill (shown only when media is Playing or Paused)
                        Item {
                            id: mediaWidget
                            visible: root.hasActiveMedia
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: Math.min(460, scene.width - 40)
                            height: 112

                            FrostedGlass {
                                anchors.fill: parent
                                rootContainer: scene
                                bgSource: scene.currentBgUrl
                                glassRadius: 26
                                blurStrength: 0.78
                                glassBrightness: 0.10
                                tintColor: Qt.rgba(0.90, 0.93, 0.96, 0.38)
                                borderColor: Qt.rgba(1, 1, 1, 0.45)
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 14
                                spacing: 14

                                // Rounded Album Art
                                Rectangle {
                                    Layout.preferredWidth: 82
                                    Layout.preferredHeight: 82
                                    radius: 16
                                    color: "#441E242E"
                                    clip: true

                                    Image {
                                        anchors.fill: parent
                                        source: root.activePlayer?.trackArtUrl ?? ""
                                        fillMode: Image.PreserveAspectCrop
                                        asynchronous: true
                                        visible: status === Image.Ready
                                    }

                                    // Fallback music note glyph
                                    Text {
                                        anchors.centerIn: parent
                                        visible: !(root.activePlayer?.trackArtUrl ?? "").length
                                        text: "♫"
                                        color: "#CCFFFFFF"
                                        font.pixelSize: 28
                                    }
                                }

                                // Track Info + Progress Scrubber
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    spacing: 3

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 8

                                        Text {
                                            Layout.fillWidth: true
                                            text: root.activePlayer?.trackTitle || "Playing Media"
                                            color: "#161B22"
                                            font.family: root.uiFont
                                            font.pixelSize: 16
                                            font.weight: Font.DemiBold
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            text: root.activePlayer?.identity ?? ""
                                            color: "#485260"
                                            font.family: root.uiFont
                                            font.pixelSize: 11
                                            font.weight: Font.Medium
                                            elide: Text.ElideRight
                                        }
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: root.activePlayer?.trackArtist || "Unknown Artist"
                                        color: "#2C3440"
                                        font.family: root.uiFont
                                        font.pixelSize: 13
                                        font.weight: Font.Normal
                                        elide: Text.ElideRight
                                    }

                                    Item { Layout.fillHeight: true }

                                    // Progress scrubber bar
                                    Item {
                                        id: scrubTrack
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 16

                                        readonly property real trackLen: Math.max(1, root.activePlayer?.length ?? 1)
                                        readonly property real progressRatio: Math.max(0, Math.min(1, scene.mediaPos / trackLen))

                                        Rectangle {
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: parent.width
                                            height: 4
                                            radius: 2
                                            color: "#401E242E"

                                            Rectangle {
                                                width: parent.width * scrubTrack.progressRatio
                                                height: parent.height
                                                radius: 2
                                                color: "#CC1E242E"
                                            }
                                        }

                                        Rectangle {
                                            width: 10
                                            height: 10
                                            radius: 5
                                            anchors.verticalCenter: parent.verticalCenter
                                            x: Math.max(0, Math.min(parent.width - width, parent.width * scrubTrack.progressRatio - width / 2))
                                            color: "#1E242E"
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            enabled: (root.activePlayer?.canSeek ?? false) && (root.activePlayer?.positionSupported ?? false)
                                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                            onClicked: mouse => {
                                                if (!root.activePlayer) return;
                                                const ratio = Math.max(0, Math.min(1, mouse.x / width));
                                                root.activePlayer.position = ratio * scrubTrack.trackLen;
                                                scene.mediaPos = root.activePlayer.position;
                                            }
                                        }
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text {
                                            text: root.formatDuration(scene.mediaPos)
                                            color: "#384250"
                                            font.family: root.uiFont
                                            font.pixelSize: 10
                                            font.weight: Font.Medium
                                        }
                                        Item { Layout.fillWidth: true }
                                        Text {
                                            text: root.formatDuration(root.activePlayer?.length ?? 0)
                                            color: "#384250"
                                            font.family: root.uiFont
                                            font.pixelSize: 10
                                            font.weight: Font.Medium
                                        }
                                    }
                                }

                                // Right: Transport Controls + Volume Slider Pill
                                ColumnLayout {
                                    Layout.preferredWidth: 118
                                    Layout.fillHeight: true
                                    spacing: 10

                                    RowLayout {
                                        Layout.alignment: Qt.AlignHCenter
                                        spacing: 10

                                        // Previous
                                        Item {
                                            width: 26; height: 26
                                            opacity: (root.activePlayer?.canGoPrevious ?? false) ? 1.0 : 0.4
                                            Canvas {
                                                anchors.centerIn: parent
                                                width: 14; height: 14
                                                onPaint: {
                                                    var ctx = getContext("2d");
                                                    ctx.clearRect(0, 0, width, height);
                                                    ctx.fillStyle = "#1E242E";
                                                    ctx.fillRect(2, 3, 2, 8);
                                                    ctx.beginPath();
                                                    ctx.moveTo(12, 3); ctx.lineTo(5, 7); ctx.lineTo(12, 11);
                                                    ctx.closePath();
                                                    ctx.fill();
                                                }
                                            }
                                            MouseArea {
                                                anchors.fill: parent
                                                enabled: root.activePlayer?.canGoPrevious ?? false
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: root.activePlayer.previous()
                                            }
                                        }

                                        // Play / Pause circular button
                                        Rectangle {
                                            width: 34; height: 34; radius: 17
                                            color: playMouse.containsMouse ? "#551E242E" : "#3A1E242E"

                                            Canvas {
                                                id: playPauseCanvas
                                                anchors.centerIn: parent
                                                width: 14; height: 14
                                                property bool playing: root.activePlayer?.isPlaying ?? false
                                                onPlayingChanged: requestPaint()
                                                onPaint: {
                                                    var ctx = getContext("2d");
                                                    ctx.clearRect(0, 0, width, height);
                                                    ctx.fillStyle = "#1E242E";
                                                    if (playing) {
                                                        ctx.fillRect(3, 2, 3, 10);
                                                        ctx.fillRect(8, 2, 3, 10);
                                                    } else {
                                                        ctx.beginPath();
                                                        ctx.moveTo(4, 2); ctx.lineTo(12, 7); ctx.lineTo(4, 12);
                                                        ctx.closePath();
                                                        ctx.fill();
                                                    }
                                                }
                                            }

                                            MouseArea {
                                                id: playMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                enabled: root.activePlayer?.canTogglePlaying ?? false
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: root.activePlayer.togglePlaying()
                                            }
                                        }

                                        // Next
                                        Item {
                                            width: 26; height: 26
                                            opacity: (root.activePlayer?.canGoNext ?? false) ? 1.0 : 0.4
                                            Canvas {
                                                anchors.centerIn: parent
                                                width: 14; height: 14
                                                onPaint: {
                                                    var ctx = getContext("2d");
                                                    ctx.clearRect(0, 0, width, height);
                                                    ctx.fillStyle = "#1E242E";
                                                    ctx.fillRect(10, 3, 2, 8);
                                                    ctx.beginPath();
                                                    ctx.moveTo(2, 3); ctx.lineTo(9, 7); ctx.lineTo(2, 11);
                                                    ctx.closePath();
                                                    ctx.fill();
                                                }
                                            }
                                            MouseArea {
                                                anchors.fill: parent
                                                enabled: root.activePlayer?.canGoNext ?? false
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: root.activePlayer.next()
                                            }
                                        }
                                    }

                                    // Volume slider pill
                                    Rectangle {
                                        id: volPill
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 22
                                        radius: 11
                                        color: "#381E242E"
                                        clip: true

                                        Rectangle {
                                            height: parent.height
                                            width: Math.max(22, parent.width * Math.max(0, Math.min(1, root.sinkVolume)))
                                            radius: 11
                                            color: "#661E242E"
                                        }

                                        Canvas {
                                            x: 7
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: 12; height: 12
                                            onPaint: {
                                                var ctx = getContext("2d");
                                                ctx.clearRect(0, 0, width, height);
                                                ctx.fillStyle = "#E6FFFFFF";
                                                ctx.beginPath();
                                                ctx.moveTo(1, 4.5); ctx.lineTo(3.5, 4.5); ctx.lineTo(6.5, 2);
                                                ctx.lineTo(6.5, 10); ctx.lineTo(3.5, 7.5); ctx.lineTo(1, 7.5);
                                                ctx.closePath();
                                                ctx.fill();
                                            }
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: mouse => {
                                                if (root.audioSink?.ready && root.audioSink?.audio)
                                                    root.audioSink.audio.volume = Math.max(0, Math.min(1, mouse.x / width));
                                            }
                                            onPositionChanged: mouse => {
                                                if (pressed && root.audioSink?.ready && root.audioSink?.audio)
                                                    root.audioSink.audio.volume = Math.max(0, Math.min(1, mouse.x / width));
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // Frosted User Pill
                        Item {
                            id: userPill
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: Math.max(210, userRow.implicitWidth + 36)
                            height: 52

                            FrostedGlass {
                                anchors.fill: parent
                                rootContainer: scene
                                bgSource: scene.currentBgUrl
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
                                    isGuest: root.isGuestUser
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: root.username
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

                        // Unlock hint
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
                                text: "Password"
                                color: "#CCFFFFFF"
                                font.family: root.uiFont
                                font.pixelSize: 11
                                font.weight: Font.Medium
                                style: Text.Raised
                                styleColor: "#40000000"
                            }
                        }
                    }

                    // Bottom-left Image Credit pill
                    Item {
                        visible: lockSurface.isPrimary
                        anchors.left: parent.left
                        anchors.bottom: parent.bottom
                        anchors.leftMargin: 22
                        anchors.bottomMargin: 22
                        width: creditRow.implicitWidth + 20
                        height: 28
                        opacity: scene.enterProgress * 0.92

                        FrostedGlass {
                            anchors.fill: parent
                            rootContainer: scene
                            bgSource: scene.currentBgUrl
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
                                text: scene.currentCredit
                                color: "#E6FFFFFF"
                                font.family: root.uiFont
                                font.pixelSize: 11
                                font.weight: Font.Normal
                            }
                        }
                    }
                }
            }
        }
    }

    IpcHandler {
        target: "arcade-lock"
        function activate(): void {
            if (lock.locked)
                return;
            root.pickRandomWallpaper();
            root.unlocking = false;
            root.unlockOpen = false;
            root.statusText = "";
            lock.locked = true;
        }
    }

    Connections {
        target: pam

        function onPamMessage() {
            if (pam.responseRequired)
                pam.respond(root.pendingPassword);
        }

        function onCompleted(result) {
            root.pendingPassword = "";
            if (root.primaryPasswordField)
                root.primaryPasswordField.clear();
            if (result === PamResult.Success) {
                root.unlocking = true;
                root.statusText = "Unlocking…";
                unlockTimer.restart();
            } else {
                root.statusText = "Incorrect password. Try again.";
                root.authFailed();
                if (root.primaryPasswordField)
                    root.primaryPasswordField.forceActiveFocus();
            }
        }
    }
}
