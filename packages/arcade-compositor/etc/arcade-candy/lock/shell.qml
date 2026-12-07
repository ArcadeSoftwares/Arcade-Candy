pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import QtQuick.Controls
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
    readonly property string fallbackWallpaper: root.isDarkTheme
        ? "file:///usr/share/wallpapers/ArcadeCandy/arcade-dark.jpg"
        : "file:///usr/share/wallpapers/ArcadeCandy/arcade-light.jpg"
    readonly property var unsplashWallpapers: [
        { url: "https://images.unsplash.com/photo-1506744038136-46273834b3fb?auto=format&fit=crop&w=2560&q=85", credit: "Photo by Bailey Zindel on Unsplash" },
        { url: "https://images.unsplash.com/photo-1470071459604-3b5ec3a7fe05?auto=format&fit=crop&w=2560&q=85", credit: "Photo by v2osk on Unsplash" },
        { url: "https://images.unsplash.com/photo-1441974231531-c6227db76b6e?auto=format&fit=crop&w=2560&q=85", credit: "Photo by Sebastian Unrau on Unsplash" },
        { url: "https://images.unsplash.com/photo-1511497584788-876760111969?auto=format&fit=crop&w=2560&q=85", credit: "Photo by Casey Horner on Unsplash" },
        { url: "https://images.unsplash.com/photo-1464822759023-fed622ff2c3b?auto=format&fit=crop&w=2560&q=85", credit: "Photo by Kalen Emsley on Unsplash" },
        { url: "https://images.unsplash.com/photo-1501785888041-af3ef285b470?auto=format&fit=crop&w=2560&q=85", credit: "Photo by Pietro De Grandi on Unsplash" }
    ]
    readonly property int pickedWallpaperIdx: Math.floor(Math.random() * unsplashWallpapers.length)
    readonly property string arcadeLogoPrimary: "file:///usr/share/plymouth/themes/arcade/logo.png"
    readonly property string arcadeLogoSecondary: "file:///usr/share/calamares/branding/arcade/logo.png"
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

    property bool unlocking: false
    property bool unlockOpen: false
    property bool powerMenuOpen: false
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

    Timer {
        id: powerCloseTimer
        interval: 180
        onTriggered: root.powerMenuOpen = false
    }

    Process {
        id: powerProc
    }
    property string pendingPassword: ""
    property var primaryPasswordField: null

    // Real system status properties
    property bool wifiConnected: false
    property bool hasWifiHardware: false
    property bool ethConnected: false
    property bool btPowered: false
    property bool capsLockOn: false
    property bool isDarkTheme: false

    // Theme tokens (all-dark when dark theme, all-light when light theme)
    readonly property color themeSurface: isDarkTheme ? "#0B0D12" : "#FFFFFF"
    readonly property color themePillBg: isDarkTheme ? "#14171F" : "#FFFFFF"
    readonly property color themePillHover: isDarkTheme ? "#222733" : "#EEF1F5"
    readonly property color themePillBorder: isDarkTheme ? "#28FFFFFF" : "#22000000"
    readonly property color themeText: isDarkTheme ? "#F5F7FA" : "#1B212A"
    readonly property color themeMutedText: isDarkTheme ? "#9CA3AF" : "#64748B"

    readonly property bool isGuestUser: username.trim() === "arcade"
    property string userAvatarPath: ""
    readonly property bool hasBattery: UPower.displayDevice.ready && UPower.displayDevice.isPresent
    readonly property int batteryPercent: hasBattery ? Math.min(100, Math.max(0, Math.round((UPower.displayDevice.percentage || 0) * 100))) : 0
    readonly property bool batteryCharging: UPower.displayDevice.state === UPowerDeviceState.Charging || UPower.displayDevice.state === UPowerDeviceState.FullyCharged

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
        command: ["sh", "-c", "wifi=0; has_wifi=0; for d in /sys/class/net/*; do if [ -d \"$d/wireless\" ]; then has_wifi=1; [ \"$(cat \"$d/operstate\" 2>/dev/null)\" = \"up\" ] && wifi=1; fi; done; eth=0; for d in /sys/class/net/*; do [ ! -d \"$d/wireless\" ] && [ \"$(basename \"$d\")\" != \"lo\" ] && [ \"$(cat \"$d/operstate\" 2>/dev/null)\" = \"up\" ] && eth=1; done; bt=0; if [ -d /sys/class/bluetooth ] && ls /sys/class/bluetooth/hci* >/dev/null 2>&1; then if command -v bluetoothctl >/dev/null 2>&1 && bluetoothctl show 2>/dev/null | grep -q \"Powered: yes\"; then bt=1; fi; fi; caps=0; for f in /sys/class/leds/*capslock/brightness; do [ -f \"$f\" ] && [ \"$(cat \"$f\" 2>/dev/null)\" = \"1\" ] && caps=1; done; dark=0; if command -v gsettings >/dev/null 2>&1 && gsettings get org.gnome.desktop.interface color-scheme 2>/dev/null | grep -qi \"dark\"; then dark=1; fi; echo \"$wifi $has_wifi $eth $bt $caps $dark\""]
        stdout: StdioCollector {
            onStreamFinished: {
                const parts = text.trim().split(/\s+/);
                if (parts.length >= 6) {
                    root.wifiConnected = parts[0] === "1";
                    root.hasWifiHardware = parts[1] === "1";
                    root.ethConnected = parts[2] === "1";
                    root.btPowered = parts[3] === "1";
                    root.capsLockOn = parts[4] === "1";
                    root.isDarkTheme = parts[5] === "1";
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
        running: lock.locked
        repeat: true
        triggeredOnStart: true
        interval: 10000
        onTriggered: {
            if (!statusProc.running)
                statusProc.running = true;
        }
    }

    signal authFailed()

    Process {
        id: syncWpProc
        command: ["sh", "-c", "[ -f \"$HOME/.config/arcade-candy/lock-wallpaper\" ] && cat \"$HOME/.config/arcade-candy/lock-wallpaper\" 2>/dev/null || true"]
        stdout: StdioCollector {
            onStreamFinished: {
                const p = text.trim();
                if (p && p !== "unsplash") {
                    root.activeWallpaper = "file://" + p;
                    root.activeCredit = p.split("/").pop().replace(/\.[^.]+$/, "");
                } else {
                    const entry = root.unsplashWallpapers[root.pickedWallpaperIdx];
                    root.activeWallpaper = entry.url;
                    root.activeCredit = entry.credit;
                }
            }
        }
        Component.onCompleted: running = true
    }

    Process {
        id: syncThemeProc
        command: ["sh", "-c", "dark=0; if [ -f \"$HOME/.config/arcade-candy/theme\" ]; then d=$(cut -d'|' -f2 \"$HOME/.config/arcade-candy/theme\" 2>/dev/null); [ -n \"$d\" ] && dark=\"$d\"; elif command -v gsettings >/dev/null 2>&1 && gsettings get org.gnome.desktop.interface color-scheme 2>/dev/null | grep -qi 'dark'; then dark=1; fi; echo \"$dark\""]
        stdout: StdioCollector {
            onStreamFinished: {
                root.isDarkTheme = (text.trim() === "1");
            }
        }
        Component.onCompleted: running = true
    }

    Process {
        id: syncAvatarProc
        command: ["sh", "-c", "for p in \"$HOME/.face\" \"$HOME/.face.icon\" \"/var/lib/AccountsService/icons/$USER\"; do [ -f \"$p\" ] && echo \"$p\" && exit 0; done; echo ''"]
        stdout: StdioCollector {
            onStreamFinished: root.userAvatarPath = text.trim()
        }
        Component.onCompleted: running = true
    }

    function syncLockState() {
        if (!syncWpProc.running)
            syncWpProc.running = true;
        if (!syncThemeProc.running)
            syncThemeProc.running = true;
        if (!syncAvatarProc.running)
            syncAvatarProc.running = true;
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
        interval: 420
        onTriggered: {
            lock.locked = false;
            root.unlocking = false;
            root.unlockOpen = false;
            root.powerMenuOpen = false;
            root.statusText = "";
        }
    }

    // Theme-aware concave quarter-circle fillet for smooth curved inner corners
    component CornerFillet: Item {
        id: filletRoot
        property real filletSize: 16
        property color filletColor: root.themeSurface
        width: filletSize
        height: filletSize

        Shape {
            width: 16
            height: 16
            scale: filletRoot.filletSize / 16.0
            transformOrigin: Item.TopLeft
            antialiasing: true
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

    // Solid theme-aware pill surface (zero blur)
    component GlassSurface: Rectangle {
        property Item blurSource: null
        property Item rootContainer: null
        property color topTint: root.themePillBg
        property color bottomTint: root.themePillBg
        property color rimColor: root.themePillBorder

        color: topTint
        antialiasing: true
        border.width: 1
        border.color: rimColor
    }

    // Avatar badge: Arcade-OS logo for guest ("arcade"), user silhouette for other accounts
    component UserAvatar: Rectangle {
        id: avatarRoot
        property bool isGuest: true
        property real size: 34

        width: size
        height: size
        radius: size / 2
        color: root.isDarkTheme ? (isGuest ? "#1E2430" : "#252B38") : (isGuest ? "#FFFFFF" : "#EAECEF")
        border.width: 1
        border.color: root.isDarkTheme ? "#28FFFFFF" : "#18000000"
        antialiasing: true
        clip: true

        Image {
            id: customAvatarImg
            visible: !avatarRoot.isGuest && root.userAvatarPath !== "" && status === Image.Ready
            anchors.fill: parent
            source: root.userAvatarPath ? ("file://" + root.userAvatarPath) : ""
            fillMode: Image.PreserveAspectCrop
            sourceSize.width: 96
            sourceSize.height: 96
            smooth: true
        }

        Image {
            id: arcadeLogoImg
            visible: avatarRoot.isGuest && status === Image.Ready
            anchors.fill: parent
            anchors.margins: Math.max(4, avatarRoot.size * 0.16)
            source: root.isDarkTheme
                ? "file:///etc/arcade-candy/desktop/assets/arcade-logo-dark.png"
                : "file:///etc/arcade-candy/desktop/assets/arcade-logo-light.png"
            fillMode: Image.PreserveAspectFit
            smooth: true
            mipmap: true
            onStatusChanged: {
                if (status === Image.Error && root.isDarkTheme && source !== root.arcadeLogoPrimary && source !== root.arcadeLogoSecondary)
                    source = root.arcadeLogoPrimary;
                else if (status === Image.Error && root.isDarkTheme && source === root.arcadeLogoPrimary)
                    source = root.arcadeLogoSecondary;
            }
        }

        Canvas {
            anchors.fill: parent
            visible: (!avatarRoot.isGuest && !customAvatarImg.visible) || (avatarRoot.isGuest && arcadeLogoImg.status !== Image.Ready)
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
        locked: Quickshell.env("ARCADE_LOCK_NOW") === "1"
        onLockedChanged: {
            if (!locked && Quickshell.env("ARCADE_LOCK_NOW") === "1")
                Qt.quit();
        }

        surface: Component {
            WlSessionLockSurface {
                id: lockSurface
                color: "transparent"

                readonly property bool isPrimary: lockSurface.screen === Quickshell.screens[0]

                Item {
                    id: scene
                    anchors.fill: parent
                    readonly property string currentBgUrl: unsplashBg.status === Image.Ready ? root.activeWallpaper : root.fallbackWallpaper
                    readonly property string currentCredit: unsplashBg.status === Image.Ready ? root.activeCredit : "Arcade Candy · Local Wallpaper"
                    property real enterProgress: 0
                    property real swipeStartY: 0
                    property real mediaPos: root.activePlayer ? root.activePlayer.position : 0

                    Component.onCompleted: lockIn.start()

                    // Poll active MPRIS position at 2Hz while playing (lightweight for VMs)
                    Timer {
                        interval: 500
                        repeat: true
                        running: lock.locked && !root.unlocking && (root.activePlayer?.isPlaying ?? false)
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
                        NumberAnimation { duration: 360; easing.type: Easing.OutQuint }
                    }

                    NumberAnimation {
                        id: lockIn
                        target: scene
                        property: "enterProgress"
                        from: 0
                        to: 1
                        duration: 500
                        easing.type: Easing.OutQuint
                    }

                    // Fullscreen background layer (macOS parallax zoom-in/out while keeping desktop transition opaque)
                    Item {
                        id: bgLayer
                        anchors.fill: parent
                        opacity: root.unlocking ? 1.0 : Math.min(1.0, scene.enterProgress * 1.4)
                        scale: root.unlocking ? 1.045 : (1.0 + (1.0 - scene.enterProgress) * 0.045)
                        Behavior on scale { NumberAnimation { duration: 420; easing.type: Easing.OutQuint } }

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

                        // Subtle dark scrim on password entry (lifts smoothly on unlock)
                        Rectangle {
                            anchors.fill: parent
                            color: root.unlocking ? "#00000000" : (root.unlockOpen ? "#52000000" : "#1A000000")
                            Behavior on color { ColorAnimation { duration: 300; easing.type: Easing.OutCubic } }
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
                            color: root.themeSurface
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
                                strokeColor: root.themeText
                                anchors.verticalCenter: parent.verticalCenter
                                svgPath: "M6.5 6.5 L17.5 17.5 L12 23 L12 1 L17.5 6.5 L6.5 17.5"
                            }

                            Row {
                                spacing: 5
                                anchors.verticalCenter: parent.verticalCenter

                                VectorIcon {
                                    iconSize: 15
                                    strokeColor: root.wifiConnected ? root.themeText : root.themeMutedText
                                    anchors.verticalCenter: parent.verticalCenter
                                    svgPath: root.wifiConnected
                                        ? "M5 12.55 A11 11 0 0 1 19.08 12.55 M1.42 9 A16 16 0 0 1 22.58 9 M8.53 16.11 A6 6 0 0 1 15.48 16.11 M12 20 L12.01 20"
                                        : "M1 1 L23 23 M16.72 11.06 A10.94 10.94 0 0 1 19 12.55 M5 12.55 A10.94 10.94 0 0 1 10.17 10.22 M10.71 5.05 A16 16 0 0 1 22.58 9 M1.42 9 A15.91 15.91 0 0 1 6.18 6.18 M8.53 16.11 A6 6 0 0 1 15.48 16.11 M12 20 L12.01 20"
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: root.wifiConnected ? "Wi-Fi" : (root.ethConnected ? "Wired" : "Offline")
                                    color: root.wifiConnected ? root.themeText : root.themeMutedText
                                    font.family: root.uiFont
                                    font.pixelSize: 11
                                    font.weight: Font.Medium
                                }
                            }

                            VectorIcon {
                                visible: root.hasAudioSink
                                iconSize: 15
                                strokeColor: root.themeText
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
                                    color: root.themeText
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
                                        border.color: root.themeText
                                        Rectangle {
                                            x: 2; y: 2; height: 7; radius: 1.2
                                            width: Math.max(2, 16 * Math.min(100, root.batteryPercent) / 100)
                                            color: root.batteryCharging ? "#4ADE80" : (root.batteryPercent <= 20 ? "#EF4444" : root.themeText)
                                        }
                                    }
                                    Rectangle {
                                        x: 21; y: 4; width: 2; height: 5; radius: 1
                                        color: root.themeMutedText
                                    }
                                }
                            }

                            Rectangle {
                                visible: root.unlockOpen
                                width: 1
                                height: 14
                                color: root.themePillBorder
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                visible: root.unlockOpen
                                anchors.verticalCenter: parent.verticalCenter
                                text: Qt.formatDate(clock.date, "ddd MMM d") + "  " + Qt.formatTime(clock.date, "hh:mm")
                                color: root.themeText
                                font.family: root.uiFont
                                font.pixelSize: 12
                                font.weight: Font.DemiBold
                            }
                        }
                    }

                    // Top-center large modern clock & date (macOS Sonoma float + scale transition)
                    Column {
                        anchors.top: parent.top
                        anchors.topMargin: Math.max(46, scene.height * 0.075)
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 2
                        opacity: (root.unlockOpen || root.unlocking) ? 0 : scene.enterProgress
                        visible: opacity > 0.01
                        scale: 0.94 + 0.06 * scene.enterProgress
                        transform: Translate {
                            y: (1 - scene.enterProgress) * -28 + (root.unlockOpen ? -36 : 0)
                            Behavior on y { NumberAnimation { duration: 380; easing.type: Easing.OutQuint } }
                        }

                        Behavior on opacity { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }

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

                    // CENTER PASSWORD ENTRY VIEW (macOS scale-up + lift unlock transition)
                    Column {
                        id: centerPasswordArea
                        visible: lockSurface.isPrimary && opacity > 0.01
                        opacity: root.unlocking ? 0 : (root.unlockOpen ? scene.enterProgress : 0)
                        scale: root.unlocking ? 1.08 : (root.unlockOpen ? 1.0 : 0.94)
                        anchors.centerIn: parent
                        anchors.verticalCenterOffset: 24
                        spacing: 16

                        Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
                        Behavior on scale { NumberAnimation { duration: 360; easing.type: Easing.OutQuint } }

                        property real shakeT: 1
                        readonly property real shakeX: 16 * Math.exp(-4 * shakeT) * Math.sin(shakeT * 7 * Math.PI)
                        transform: Translate {
                            x: centerPasswordArea.shakeX
                            y: root.unlocking ? -24 : (root.unlockOpen ? 0 : 18)
                            Behavior on y { NumberAnimation { duration: 360; easing.type: Easing.OutQuint } }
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
                                radius: 23
                                topTint: root.statusText.length > 0 && !pam.active ? (root.isDarkTheme ? "#3B181E" : "#FEF2F2") : root.themePillBg
                                rimColor: root.statusText.length > 0 && !pam.active ? "#EF4444" : root.themePillBorder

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
                                        color: root.showPassword ? root.themeText : "transparent"
                                        cursorVisible: root.showPassword || text.length === 0
                                        selectionColor: root.isDarkTheme ? "#44FFFFFF" : "#331B212A"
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
                                                            color: root.themeText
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
                                                                fillColor: root.themeText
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
                                            strokeColor: root.themeMutedText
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
                                    topTint: lockSubmitMouse.containsMouse ? root.themePillHover : root.themePillBg
                                    rimColor: root.themePillBorder
                                }

                                VectorIcon {
                                    anchors.centerIn: parent
                                    visible: !pam.active
                                    iconSize: 18
                                    strokeColor: root.themeText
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
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: lockCapsRow.implicitWidth + 22
                            height: 28
                            radius: 14
                            topTint: "#FEF3C7"
                            rimColor: "#F59E0B"

                            Row {
                                id: lockCapsRow
                                anchors.centerIn: parent
                                spacing: 6

                                VectorIcon {
                                    iconSize: 13
                                    strokeColor: "#92400E"
                                    anchors.verticalCenter: parent.verticalCenter
                                    svgPath: "M12 3 L4 11 L9 11 L9 17 L15 17 L15 11 L20 11 Z M7 21 L17 21"
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "Caps lock is active"
                                    color: "#92400E"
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
                            topTint: cancelMouse.containsMouse ? root.themePillHover : root.themePillBg
                            rimColor: root.themePillBorder
                        }

                        Text {
                            anchors.centerIn: parent
                            text: "Cancel"
                            color: root.themeText
                            font.family: root.uiFont
                            font.pixelSize: 14
                            font.weight: Font.Medium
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

                        // Theme-Aware Pill-Shaped Media Bar: Faded Cover Backdrop + Multi-Layer Animated Music Waves
                        Item {
                            id: mediaWidget
                            visible: root.hasActiveMedia
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: Math.min(500, scene.width - 40)
                            height: 126

                            GlassSurface {
                                anchors.fill: parent
                                radius: 34
                                topTint: root.themePillBg
                                rimColor: root.themePillBorder
                            }

                            // Soft-faded album art centered/blended seamlessly into the card (no hard square edges)
                            Item {
                                anchors.fill: parent
                                anchors.margins: 12
                                visible: (root.activePlayer?.trackArtUrl ?? "").length > 0

                                Image {
                                    id: coverBackdropImg
                                    anchors.centerIn: parent
                                    width: Math.min(parent.width * 0.65, 220)
                                    height: parent.height
                                    source: root.activePlayer?.trackArtUrl ?? ""
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                    opacity: status === Image.Ready ? (root.isDarkTheme ? 0.36 : 0.24) : 0
                                }

                                // Horizontal edge fade so cover art dissolves smoothly into the glass pill
                                Rectangle {
                                    anchors.fill: parent
                                    gradient: Gradient {
                                        orientation: Gradient.Horizontal
                                        GradientStop { position: 0.0; color: root.themeSurface }
                                        GradientStop { position: 0.25; color: "transparent" }
                                        GradientStop { position: 0.75; color: "transparent" }
                                        GradientStop { position: 1.0; color: root.themeSurface }
                                    }
                                }

                                // Vertical edge fade
                                Rectangle {
                                    anchors.fill: parent
                                    gradient: Gradient {
                                        GradientStop { position: 0.0; color: root.themeSurface }
                                        GradientStop { position: 0.22; color: "transparent" }
                                        GradientStop { position: 0.78; color: "transparent" }
                                        GradientStop { position: 1.0; color: root.themeSurface }
                                    }
                                }
                            }

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 22
                                anchors.rightMargin: 22
                                anchors.topMargin: 12
                                anchors.bottomMargin: 12
                                spacing: 3

                                // Top Row: Source + Track Title & Artist
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8

                                    Text {
                                        text: "♫"
                                        color: "#EC4899"
                                        font.pixelSize: 13
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: (root.activePlayer?.trackTitle || "Playing Media") + ((root.activePlayer?.trackArtist ?? "").length > 0 ? ("  ·  " + root.activePlayer.trackArtist) : "")
                                        color: root.themeText
                                        font.family: root.uiFont
                                        font.pixelSize: 13
                                        font.weight: Font.DemiBold
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        text: root.activePlayer?.identity ?? ""
                                        color: root.themeMutedText
                                        font.family: root.uiFont
                                        font.pixelSize: 10
                                        font.weight: Font.Medium
                                    }
                                }

                                // Multi-Layer Animated Music Wave Scrubber (like One UI 7)
                                Item {
                                    id: scrubTrack
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 30

                                    readonly property real trackLen: Math.max(1, root.activePlayer?.length ?? 1)
                                    readonly property real progressRatio: Math.max(0, Math.min(1, scene.mediaPos / trackLen))
                                    readonly property bool isPlaying: root.activePlayer?.isPlaying ?? false
                                    property real wavePhase: 0

                                    Timer {
                                        interval: 50
                                        repeat: true
                                        running: lock.locked && root.hasActiveMedia && scrubTrack.isPlaying && !root.unlockOpen
                                        onTriggered: {
                                            scrubTrack.wavePhase = (scrubTrack.wavePhase + 0.18) % (Math.PI * 2);
                                            waveCanvas.requestPaint();
                                        }
                                    }

                                    onProgressRatioChanged: waveCanvas.requestPaint()
                                    onWidthChanged: waveCanvas.requestPaint()

                                    Canvas {
                                        id: waveCanvas
                                        anchors.fill: parent
                                        onPaint: {
                                            var ctx = getContext("2d");
                                            ctx.clearRect(0, 0, width, height);
                                            var midY = height * 0.56;
                                            var px = Math.max(8, Math.min(width - 8, width * scrubTrack.progressRatio));

                                            // Unplayed flat track
                                            ctx.strokeStyle = root.isDarkTheme ? "rgba(255,255,255,0.24)" : "rgba(30,36,46,0.22)";
                                            ctx.lineWidth = 2;
                                            ctx.beginPath();
                                            ctx.moveTo(px, midY);
                                            ctx.lineTo(width, midY);
                                            ctx.stroke();

                                            // 3 overlapping translucent waves (Amber/Coral, Magenta/Pink, Violet/Blue)
                                            var waves = [
                                                { c1: "rgba(245, 158, 11, 0.72)", c2: "rgba(239, 68, 68, 0.72)", freq: 0.065, speed: 1.0, phaseOff: 0.0, ampScale: 1.0 },
                                                { c1: "rgba(236, 72, 153, 0.78)", c2: "rgba(168, 85, 247, 0.78)", freq: 0.088, speed: -1.2, phaseOff: 1.4, ampScale: 0.85 },
                                                { c1: "rgba(99, 102, 241, 0.68)", c2: "rgba(236, 72, 153, 0.68)", freq: 0.115, speed: 1.5, phaseOff: 2.7, ampScale: 0.72 }
                                            ];
                                            var baseAmp = scrubTrack.isPlaying ? 9.5 : 3.0;

                                            for (var w = 0; w < waves.length; w++) {
                                                var cfg = waves[w];
                                                var g = ctx.createLinearGradient(0, 0, Math.max(1, px), 0);
                                                g.addColorStop(0.0, cfg.c1);
                                                g.addColorStop(1.0, cfg.c2);

                                                ctx.beginPath();
                                                ctx.moveTo(0, midY);
                                                for (var x = 0; x <= px; x += 3) {
                                                    var env = Math.sin(Math.min(1, x / Math.max(1, px)) * Math.PI);
                                                    var s = Math.abs(Math.sin(x * cfg.freq - scrubTrack.wavePhase * cfg.speed + cfg.phaseOff));
                                                    var y = midY - s * baseAmp * cfg.ampScale * (0.25 + 0.75 * env);
                                                    ctx.lineTo(x, y);
                                                }
                                                ctx.lineTo(px, midY);
                                                ctx.closePath();
                                                ctx.fillStyle = g;
                                                ctx.fill();
                                            }

                                            // Crisp glowing baseline along played segment
                                            ctx.strokeStyle = root.isDarkTheme ? "rgba(255,255,255,0.85)" : "rgba(255,255,255,0.95)";
                                            ctx.lineWidth = 2;
                                            ctx.beginPath();
                                            ctx.moveTo(0, midY);
                                            ctx.lineTo(px, midY);
                                            ctx.stroke();

                                            // Glowing ring thumb
                                            ctx.beginPath();
                                            ctx.arc(px, midY, 8.5, 0, Math.PI * 2);
                                            ctx.fillStyle = "rgba(236, 72, 153, 0.34)";
                                            ctx.fill();

                                            ctx.beginPath();
                                            ctx.arc(px, midY, 5.2, 0, Math.PI * 2);
                                            ctx.fillStyle = "#EC4899";
                                            ctx.fill();
                                            ctx.lineWidth = 2;
                                            ctx.strokeStyle = "#FFFFFF";
                                            ctx.stroke();
                                        }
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
                                        onPositionChanged: mouse => {
                                            if (pressed && root.activePlayer) {
                                                const ratio = Math.max(0, Math.min(1, mouse.x / width));
                                                root.activePlayer.position = ratio * scrubTrack.trackLen;
                                                scene.mediaPos = root.activePlayer.position;
                                            }
                                        }
                                    }
                                }

                                // Timestamps + Centered Transport Controls (Previous / Play-Pause / Next)
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 12

                                    Text {
                                        text: root.formatDuration(scene.mediaPos)
                                        color: root.themeMutedText
                                        font.family: root.uiFont
                                        font.pixelSize: 10
                                        font.weight: Font.Medium
                                    }

                                    Item { Layout.fillWidth: true }

                                    // Previous
                                    Item {
                                        width: 28; height: 28
                                        opacity: (root.activePlayer?.canGoPrevious ?? false) ? 1.0 : 0.4
                                        Image {
                                            id: lockPrevImg
                                            anchors.centerIn: parent
                                            width: 14; height: 14
                                            source: "file:///etc/arcade-candy/desktop/system_icons/media-prev.svg"
                                            sourceSize.width: 28; sourceSize.height: 28
                                            fillMode: Image.PreserveAspectFit
                                            smooth: true
                                            visible: false
                                        }
                                        MultiEffect {
                                            anchors.fill: lockPrevImg
                                            source: lockPrevImg
                                            colorization: 1.0
                                            colorizationColor: root.themeText
                                            visible: lockPrevImg.status === Image.Ready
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
                                        color: root.isDarkTheme
                                            ? (playMouse.containsMouse ? "#45FFFFFF" : "#28FFFFFF")
                                            : (playMouse.containsMouse ? "#301E242E" : "#1C1E242E")

                                        Image {
                                            id: lockPlayImg
                                            anchors.centerIn: parent
                                            width: 14; height: 14
                                            source: "file:///etc/arcade-candy/desktop/system_icons/play.svg"
                                            sourceSize.width: 28; sourceSize.height: 28
                                            fillMode: Image.PreserveAspectFit
                                            smooth: true
                                            visible: false
                                        }
                                        MultiEffect {
                                            anchors.fill: lockPlayImg
                                            source: lockPlayImg
                                            colorization: 1.0
                                            colorizationColor: root.themeText
                                            visible: !(root.activePlayer?.isPlaying ?? false) && lockPlayImg.status === Image.Ready
                                        }

                                        Row {
                                            anchors.centerIn: parent
                                            spacing: 3
                                            visible: (root.activePlayer?.isPlaying ?? false)
                                            Rectangle { width: 3; height: 11; radius: 1; color: root.themeText }
                                            Rectangle { width: 3; height: 11; radius: 1; color: root.themeText }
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
                                        width: 28; height: 28
                                        opacity: (root.activePlayer?.canGoNext ?? false) ? 1.0 : 0.4
                                        Image {
                                            id: lockNextImg
                                            anchors.centerIn: parent
                                            width: 14; height: 14
                                            source: "file:///etc/arcade-candy/desktop/system_icons/media-next.svg"
                                            sourceSize.width: 28; sourceSize.height: 28
                                            fillMode: Image.PreserveAspectFit
                                            smooth: true
                                            visible: false
                                        }
                                        MultiEffect {
                                            anchors.fill: lockNextImg
                                            source: lockNextImg
                                            colorization: 1.0
                                            colorizationColor: root.themeText
                                            visible: lockNextImg.status === Image.Ready
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            enabled: root.activePlayer?.canGoNext ?? false
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.activePlayer.next()
                                        }
                                    }

                                    Item { Layout.fillWidth: true }

                                    Text {
                                        text: root.formatDuration(root.activePlayer?.length ?? 0)
                                        color: root.themeMutedText
                                        font.family: root.uiFont
                                        font.pixelSize: 10
                                        font.weight: Font.Medium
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
                                radius: 26
                                topTint: userPillMouse.containsMouse ? root.themePillHover : root.themePillBg
                                rimColor: root.themePillBorder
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
                                color: root.themeText
                                font.family: root.uiFont
                                font.pixelSize: 16
                                font.weight: Font.Medium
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
                            topTint: root.themePillBg
                            rimColor: root.themePillBorder
                        }

                        Row {
                            id: creditRow
                            anchors.centerIn: parent
                            spacing: 6

                            VectorIcon {
                                iconSize: 13
                                strokeColor: root.themeMutedText
                                anchors.verticalCenter: parent.verticalCenter
                                svgPath: "M23 19 A2 2 0 0 1 21 21 L3 21 A2 2 0 0 1 1 19 L1 8 A2 2 0 0 1 3 6 L7 6 L9 3 L15 3 L17 6 L21 6 A2 2 0 0 1 23 8 Z M12 17 A4 4 0 1 0 12 9 A4 4 0 1 0 12 17"
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: scene.currentCredit
                                color: root.themeText
                                font.family: root.uiFont
                                font.pixelSize: 11
                                font.weight: Font.Medium
                            }
                        }
                    }
                    // Theme-aware outer page border frame with smooth curved inner corners
                    Item {
                        visible: lockSurface.isPrimary
                        anchors.fill: parent
                        z: 28
                        opacity: scene.enterProgress

                        Rectangle {
                            anchors.fill: parent
                            color: "transparent"
                            border.width: 8
                            border.color: root.themeSurface
                        }

                        CornerFillet { anchors.top: parent.top; anchors.left: parent.left; anchors.topMargin: 8; anchors.leftMargin: 8; filletSize: 18; rotation: 0 }
                        CornerFillet { anchors.top: parent.top; anchors.right: parent.right; anchors.topMargin: 8; anchors.rightMargin: 8; filletSize: 18; rotation: 90 }
                        CornerFillet { anchors.bottom: parent.bottom; anchors.right: parent.right; anchors.bottomMargin: 8; anchors.rightMargin: 8; filletSize: 18; rotation: 180 }
                        CornerFillet { anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.bottomMargin: 8; anchors.leftMargin: 8; filletSize: 18; rotation: 270 }
                    }

                    // Right-edge Bookmark Power Tab: shrinks smoothly into the right edge when password screen opens
                    Item {
                        id: powerBookmark
                        visible: lockSurface.isPrimary && width > 1
                        z: 29
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.rightMargin: 8
                        anchors.bottomMargin: 20
                        width: root.unlockOpen ? 0 : (root.powerMenuOpen ? 184 : 48)
                        height: root.unlockOpen ? 46 : (root.powerMenuOpen ? 160 : 46)
                        opacity: root.unlockOpen ? 0 : scene.enterProgress

                        Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.InOutCubic } }
                        Behavior on width { NumberAnimation { duration: 260; easing.type: Easing.InOutCubic } }
                        Behavior on height { NumberAnimation { duration: 260; easing.type: Easing.InOutCubic } }

                        HoverHandler {
                            enabled: !root.unlockOpen
                            onHoveredChanged: {
                                if (hovered && !root.unlockOpen) {
                                    powerCloseTimer.stop();
                                    root.powerMenuOpen = true;
                                } else {
                                    powerCloseTimer.restart();
                                }
                            }
                        }

                        // Smooth S-curve fillets scaling cleanly with the bookmark tab
                        CornerFillet {
                            anchors.bottom: parent.top
                            anchors.right: parent.right
                            filletSize: 14 * Math.min(1, powerBookmark.width / 32.0)
                            rotation: 180
                            visible: filletSize > 0.5
                        }
                        CornerFillet {
                            anchors.top: parent.bottom
                            anchors.right: parent.right
                            filletSize: 14 * Math.min(1, powerBookmark.width / 32.0)
                            rotation: 90
                            visible: filletSize > 0.5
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
                                color: root.themeSurface
                            }

                            // Compact Bookmark Icon (visible when collapsed)
                            VectorIcon {
                                anchors.centerIn: parent
                                iconSize: 19
                                strokeColor: root.themeText
                                opacity: root.powerMenuOpen ? 0 : 1
                                visible: opacity > 0.01
                                Behavior on opacity { NumberAnimation { duration: 140 } }
                                svgPath: "M18.36 6.64 A9 9 0 1 1 5.64 6.64 M12 2 L12 12"
                            }

                            // Expanded Power Off / Restart menu (visible when hovered)
                            ColumnLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                anchors.topMargin: 10
                                anchors.bottomMargin: 10
                                spacing: 7
                                opacity: root.powerMenuOpen && !root.unlockOpen ? 1 : 0
                                visible: opacity > 0.01
                                Behavior on opacity { NumberAnimation { duration: 200 } }

                                Repeater {
                                    model: [
                                        { label: "Change Session", svg: "M9 21 L5 21 A2 2 0 0 1 3 19 L3 5 A2 2 0 0 1 5 3 L9 3 M16 17 L21 12 L16 7 M21 12 L9 12", command: ["sh", "-c", "loginctl terminate-session \"${XDG_SESSION_ID}\" >/dev/null 2>&1 || pkill -TERM wayfire"], accent: false },
                                        { label: "Restart", svg: "M23 4 L23 10 L17 10 M20.49 15 A9 9 0 1 1 18.37 5.64 L23 10", command: ["systemctl", "reboot"], accent: false },
                                        { label: "Power Off", svg: "M18.36 6.64 A9 9 0 1 1 5.64 6.64 M12 2 L12 12", command: ["systemctl", "poweroff"], accent: true }
                                    ]
                                    delegate: Rectangle {
                                        id: powerActionItem
                                        required property var modelData
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        radius: 13
                                        antialiasing: true
                                        color: {
                                            if (root.isDarkTheme)
                                                return pItemMouse.containsMouse ? (powerActionItem.modelData.accent ? "#3D2026" : "#252A36") : "#161922";
                                            return pItemMouse.containsMouse ? (powerActionItem.modelData.accent ? "#FEE2E2" : "#E8ECF2") : "#F4F5F7";
                                        }

                                        Row {
                                            anchors.verticalCenter: parent.verticalCenter
                                            anchors.left: parent.left
                                            anchors.leftMargin: 12
                                            spacing: 10

                                            VectorIcon {
                                                anchors.verticalCenter: parent.verticalCenter
                                                iconSize: 17
                                                strokeColor: {
                                                    if (powerActionItem.modelData.accent && pItemMouse.containsMouse)
                                                        return root.isDarkTheme ? "#FF7B8B" : "#DC2626";
                                                    return root.themeText;
                                                }
                                                svgPath: powerActionItem.modelData.svg
                                            }

                                            Text {
                                                anchors.verticalCenter: parent.verticalCenter
                                                text: powerActionItem.modelData.label
                                                color: {
                                                    if (powerActionItem.modelData.accent && pItemMouse.containsMouse)
                                                        return root.isDarkTheme ? "#FF8E9C" : "#DC2626";
                                                    return root.themeText;
                                                }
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
                }
            }
        }
    }

    IpcHandler {
        target: "arcade-lock"
        function activate(): void {
            if (lock.locked)
                return;
            root.syncLockState();
            root.unlocking = false;
            root.unlockOpen = false;
            root.powerMenuOpen = false;
            root.statusText = "";
            lock.locked = true;
        }
        function syncWallpaper(): void {
            root.syncLockState();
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
