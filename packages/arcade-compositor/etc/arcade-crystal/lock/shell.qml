pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Shapes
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
    property bool transitionActive: false
    property string statusText: ""

    onUnlockOpenChanged: {
        transitionActive = true;
        transitionTimer.restart();
    }

    Timer {
        id: transitionTimer
        interval: 420
        onTriggered: root.transitionActive = false
    }
    property string pendingPassword: ""
    property var primaryPasswordField: null

    // Real system status properties
    property bool wifiConnected: false
    property bool hasWifiHardware: false
    property bool ethConnected: false
    property bool btPowered: false
    property bool capsLockOn: false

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
        running: root.unlockOpen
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

    // Native GPU-antialiased vector SVG path icon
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
                color: "transparent"

                readonly property bool isPrimary: lockSurface.screen === Quickshell.screens[0]

                Item {
                    id: scene
                    anchors.fill: parent
                    opacity: enterProgress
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

                    // Fullscreen background layer (smooth fade & unblur on unlock, zero black flash)
                    Item {
                        id: bgLayer
                        anchors.fill: parent
                        scale: root.unlocking ? 1.03 : 1.0
                        Behavior on scale { NumberAnimation { duration: 280; easing.type: Easing.InOutCubic } }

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
                            blur: root.unlocking ? 0.0 : (root.unlockOpen ? 0.56 : 0.0)
                            brightness: root.unlocking ? 0.0 : (root.unlockOpen ? -0.05 : 0.0)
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

                    // Top-right dark edge-docked Status Bar (expands smoothly with curved edges to show date & time on password screen)
                    Item {
                        id: lockTopStatusDock
                        visible: lockSurface.isPrimary
                        z: 29
                        anchors.top: parent.top
                        anchors.right: parent.right
                        anchors.topMargin: 8
                        anchors.rightMargin: 8
                        width: lockStatusRow.implicitWidth + 28
                        height: 34
                        opacity: scene.enterProgress

                        Behavior on width { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }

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

                        CornerFillet {
                            anchors.top: parent.top
                            anchors.right: parent.left
                            filletSize: 14
                            rotation: 90
                        }

                        CornerFillet {
                            anchors.top: parent.bottom
                            anchors.right: parent.right
                            filletSize: 14
                            rotation: 90
                        }

                        Row {
                            id: lockStatusRow
                            anchors.centerIn: parent
                            spacing: 12

                            VectorIcon {
                                visible: root.btPowered
                                iconSize: 15
                                strokeColor: "#F5FFFFFF"
                                anchors.verticalCenter: parent.verticalCenter
                                svgPath: "M6.5 6.5 L17.5 17.5 L12 23 L12 1 L17.5 6.5 L6.5 17.5"
                            }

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
                                svgPath: root.sinkMuted
                                    ? "M11 5 L6 9 L2 9 L2 15 L6 15 L11 19 Z M23 9 L17 15 M17 9 L23 15"
                                    : "M11 5 L6 9 L2 9 L2 15 L6 15 L11 19 Z M15.54 8.46 A5 5 0 0 1 15.54 15.54 M19.07 4.93 A10 10 0 0 1 19.07 19.07"
                            }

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

                    // Top-center large modern clock & date (hidden when password screen opens)
                    Column {
                        anchors.top: parent.top
                        anchors.topMargin: Math.max(46, scene.height * 0.075)
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 2
                        opacity: root.unlockOpen ? 0 : scene.enterProgress
                        visible: opacity > 0.01
                        transform: Translate {
                            y: (1 - scene.enterProgress) * -14 + (root.unlockOpen ? -36 : 0)
                            Behavior on y { NumberAnimation { duration: 320; easing.type: Easing.InOutCubic } }
                        }

                        Behavior on opacity { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }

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

                            GlassSurface {
                                id: passPillBox
                                anchors.fill: parent
                                blurSource: bgBlurredFull
                                rootContainer: scene
                                radius: 23
                                topTint: root.statusText.length > 0 && !pam.active ? Qt.rgba(0.82, 0.18, 0.22, 0.48) : Qt.rgba(0.14, 0.17, 0.22, 0.36)
                                bottomTint: root.statusText.length > 0 && !pam.active ? Qt.rgba(0.72, 0.14, 0.18, 0.56) : Qt.rgba(0.08, 0.10, 0.14, 0.46)
                                rimColor: root.errorText.length > 0 ? "#EEFF6B6B" : "#E6FFFFFF"

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 18
                                    anchors.rightMargin: 12
                                    spacing: 8

                                    TextField {
                                        id: passwordField
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        clip: true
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
                                        Keys.onPressed: event => {
                                            if (event.key === Qt.Key_CapsLock && !capsProc.running)
                                                capsProc.running = true;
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

                                        Item {
                                            anchors.fill: parent
                                            clip: true
                                            visible: !root.showPassword && passwordField.text.length > 0

                                            Row {
                                                anchors.verticalCenter: parent.verticalCenter
                                                x: Math.min(0, parent.width - implicitWidth)
                                                spacing: 7

                                                Repeater {
                                                    model: 32
                                                    delegate: Item {
                                                        id: lockShapeItem
                                                        required property int index
                                                        readonly property bool active: index < passwordField.text.length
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

                                                        Rectangle {
                                                            anchors.centerIn: parent
                                                            visible: lockShapeItem.index % 4 !== 3
                                                            width: (lockShapeItem.index % 4 === 2) ? 7.5 : 8.5
                                                            height: (lockShapeItem.index % 4 === 2) ? 7.5 : 8.5
                                                            radius: (lockShapeItem.index % 4 === 0) ? 4.25 : ((lockShapeItem.index % 4 === 1) ? 2 : 1.5)
                                                            rotation: (lockShapeItem.index % 4 === 2) ? 45 : 0
                                                            color: "#F5FFFFFF"
                                                            antialiasing: true
                                                        }

                                                        Shape {
                                                            anchors.centerIn: parent
                                                            visible: lockShapeItem.index % 4 === 3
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

                            Item {
                                anchors.left: passPillBox.right
                                anchors.leftMargin: 12
                                anchors.verticalCenter: passPillBox.verticalCenter
                                width: 46
                                height: 46

                                GlassSurface {
                                    anchors.fill: parent
                                    radius: 23
                                    topTint: lockSubmitMouse.containsMouse ? Qt.rgba(0.22, 0.25, 0.32, 0.58) : Qt.rgba(0.14, 0.17, 0.22, 0.44)
                                    bottomTint: lockSubmitMouse.containsMouse ? Qt.rgba(0.14, 0.17, 0.22, 0.66) : Qt.rgba(0.08, 0.10, 0.14, 0.54)
                                    rimColor: Qt.rgba(1, 1, 1, 0.42)
                                }

                                VectorIcon {
                                    anchors.centerIn: parent
                                    visible: !pam.active
                                    iconSize: 18
                                    strokeColor: "#F5FFFFFF"
                                    svgPath: "M9 18 L15 12 L9 6"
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

                        // Caps Lock active warning pill
                        GlassSurface {
                            visible: root.capsLockOn
                            blurSource: bgBlurredFull
                            rootContainer: scene
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: lockCapsRow.implicitWidth + 22
                            height: 28
                            radius: 14
                            topTint: Qt.rgba(0.95, 0.70, 0.18, 0.30)
                            bottomTint: Qt.rgba(0.85, 0.55, 0.10, 0.38)
                            rimColor: Qt.rgba(1, 0.85, 0.45, 0.55)

                            Row {
                                id: lockCapsRow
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

                        GlassSurface {
                            anchors.fill: parent
                            radius: 22
                            topTint: cancelMouse.containsMouse ? Qt.rgba(0.22, 0.25, 0.32, 0.58) : Qt.rgba(0.14, 0.17, 0.22, 0.44)
                            bottomTint: cancelMouse.containsMouse ? Qt.rgba(0.14, 0.17, 0.22, 0.66) : Qt.rgba(0.08, 0.10, 0.14, 0.54)
                            rimColor: Qt.rgba(1, 1, 1, 0.40)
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

                            GlassSurface {
                                anchors.fill: parent
                                radius: 26
                                topTint: Qt.rgba(0.88, 0.91, 0.96, 0.72)
                                bottomTint: Qt.rgba(0.80, 0.84, 0.90, 0.64)
                                rimColor: Qt.rgba(1, 1, 1, 0.48)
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

                        // Frosted User Pill (equal 6px margin around 40px avatar, sized by username)
                        Item {
                            id: userPill
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 6 + 40 + 12 + lockIdleUserName.implicitWidth + 20
                            height: 52

                            GlassSurface {
                                anchors.fill: parent
                                blurSource: bgBlurredFull
                                rootContainer: scene
                                radius: 26
                                topTint: userPillMouse.containsMouse ? Qt.rgba(0.20, 0.24, 0.30, 0.46) : Qt.rgba(0.14, 0.17, 0.22, 0.34)
                                bottomTint: userPillMouse.containsMouse ? Qt.rgba(0.12, 0.14, 0.20, 0.54) : Qt.rgba(0.08, 0.10, 0.14, 0.42)
                                rimColor: Qt.rgba(1, 1, 1, 0.40)
                            }

                            UserAvatar {
                                id: lockIdleAvatar
                                size: 40
                                isGuest: root.isGuestUser
                                anchors.left: parent.left
                                anchors.leftMargin: 6
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                id: lockIdleUserName
                                anchors.left: lockIdleAvatar.right
                                anchors.leftMargin: 12
                                anchors.verticalCenter: parent.verticalCenter
                                text: root.username
                                color: "#FFFFFF"
                                font.family: root.uiFont
                                font.pixelSize: 16
                                font.weight: Font.Medium
                                style: Text.Raised
                                styleColor: "#28000000"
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

                        GlassSurface {
                            anchors.fill: parent
                            radius: 14
                            topTint: Qt.rgba(0.10, 0.12, 0.16, 0.36)
                            bottomTint: Qt.rgba(0.06, 0.08, 0.12, 0.46)
                            rimColor: Qt.rgba(1, 1, 1, 0.24)
                        }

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
                                text: scene.currentCredit
                                color: "#E6FFFFFF"
                                font.family: root.uiFont
                                font.pixelSize: 11
                                font.weight: Font.Normal
                            }
                        }
                    }
                    // Always-dark outer page border frame with smooth curved inner corners
                    Item {
                        visible: lockSurface.isPrimary
                        anchors.fill: parent
                        z: 28
                        opacity: scene.enterProgress

                        Rectangle {
                            anchors.fill: parent
                            color: "transparent"
                            border.width: 8
                            border.color: "#14171F"
                        }

                        CornerFillet { anchors.top: parent.top; anchors.left: parent.left; anchors.topMargin: 8; anchors.leftMargin: 8; filletSize: 18; rotation: 0 }
                        CornerFillet { anchors.top: parent.top; anchors.right: parent.right; anchors.topMargin: 8; anchors.rightMargin: 8; filletSize: 18; rotation: 90 }
                        CornerFillet { anchors.bottom: parent.bottom; anchors.right: parent.right; anchors.bottomMargin: 8; anchors.rightMargin: 8; filletSize: 18; rotation: 180 }
                        CornerFillet { anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.bottomMargin: 8; anchors.leftMargin: 8; filletSize: 18; rotation: 270 }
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
