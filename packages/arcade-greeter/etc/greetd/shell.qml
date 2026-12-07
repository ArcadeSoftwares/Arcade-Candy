pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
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
    readonly property string fallbackWallpaper: "file:///usr/share/wallpapers/ArcadeCandy/arcade-light.jpg"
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
    property var userAvatars: ({})
    property string selectedUser: "arcade"
    property var availableSessions: [{ name: "Arcade Candy", exec: "arcade-session" }]
    property string selectedSessionName: "Arcade Candy"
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
    property bool hasWifiHardware: false
    property bool ethConnected: false
    property bool btPowered: false
    property bool capsLockOn: false
    property bool isDarkTheme: false

    // Theme tokens (all-dark when dark theme, all-light when light theme)
    readonly property color themeSurface: isDarkTheme ? "#0B0D12" : "#FFFFFF"
    readonly property color themePillBg: isDarkTheme ? "#14171F" : "#FFFFFF"
    readonly property color themePillHover: isDarkTheme ? "#222733" : "#EEF1F5"
    readonly property color themePillSubtle: isDarkTheme ? "#1B1F2A" : "#F4F5F7"
    readonly property color themePillBorder: isDarkTheme ? "#28FFFFFF" : "#22000000"
    readonly property color themeText: isDarkTheme ? "#F5F7FA" : "#1B212A"
    readonly property color themeMutedText: isDarkTheme ? "#9CA3AF" : "#64748B"

    readonly property bool passwordless: selectedUser.trim() === passwordlessUser
    readonly property bool hasBattery: UPower.displayDevice.ready && UPower.displayDevice.isPresent
    readonly property int batteryPercent: hasBattery ? Math.min(100, Math.max(0, Math.round((UPower.displayDevice.percentage || 0) * 100))) : 0
    readonly property bool batteryCharging: UPower.displayDevice.state === UPowerDeviceState.Charging || UPower.displayDevice.state === UPowerDeviceState.FullyCharged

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
        id: avatarsProc
        running: true
        command: ["sh", "-c", "for u in $(awk -F: '$3>=1000 && $3<60000 {print $1}' /etc/passwd 2>/dev/null); do for p in \"/var/lib/AccountsService/icons/$u\" \"/home/$u/.face\"; do if [ -f \"$p\" ]; then printf '%s\\t%s\\n' \"$u\" \"$p\"; break; fi; done; done"]
        stdout: StdioCollector {
            onStreamFinished: {
                const map = {};
                const lines = text.trim().split("\n");
                for (let i = 0; i < lines.length; i++) {
                    const p = lines[i].split("\t");
                    if (p.length >= 2 && p[0] && p[1]) map[p[0]] = p[1];
                }
                root.userAvatars = map;
            }
        }
    }

    Process {
        id: sessionsProc
        running: true
        command: [
            "sh", "-c",
            "for f in /usr/share/wayland-sessions/*.desktop /usr/local/share/wayland-sessions/*.desktop /usr/share/xsessions/*.desktop /usr/local/share/xsessions/*.desktop; do " +
            "  [ -f \"$f\" ] || continue; " +
            "  grep -qi '^Hidden=true' \"$f\" && continue; " +
            "  grep -qi '^NoDisplay=true' \"$f\" && continue; " +
            "  name=$(grep -m1 '^Name=' \"$f\" | cut -d= -f2-); " +
            "  exec_cmd=$(grep -m1 '^Exec=' \"$f\" | cut -d= -f2-); " +
            "  try_exec=$(grep -m1 '^TryExec=' \"$f\" | cut -d= -f2-); " +
            "  [ -n \"$name\" ] && [ -n \"$exec_cmd\" ] || continue; " +
            "  if [ -n \"$try_exec\" ]; then command -v \"$try_exec\" >/dev/null 2>&1 || [ -x \"$try_exec\" ] || continue; fi; " +
            "  bin=$(printf '%s' \"$exec_cmd\" | awk '{print $1}'); " +
            "  command -v \"$bin\" >/dev/null 2>&1 || [ -x \"$bin\" ] || continue; " +
            "  printf '%s\\t%s\\n' \"$name\" \"$exec_cmd\"; " +
            "done"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n");
                const list = [];
                const seen = {};
                for (const line of lines) {
                    const parts = line.split("\t");
                    if (parts.length >= 2 && parts[0].length > 0 && parts[1].length > 0 && !seen[parts[0]]) {
                        seen[parts[0]] = true;
                        list.push({ name: parts[0], exec: parts[1] });
                    }
                }
                // Keep Arcade Candy first when available
                list.sort((a, b) => {
                    if (a.name === "Arcade Candy") return -1;
                    if (b.name === "Arcade Candy") return 1;
                    return a.name.localeCompare(b.name);
                });
                if (list.length > 0) {
                    root.availableSessions = list;
                    let stillValid = false;
                    for (let i = 0; i < list.length; i++) {
                        if (list[i].name === root.selectedSessionName) {
                            root.selectedSessionExec = list[i].exec;
                            stillValid = true;
                            break;
                        }
                    }
                    if (!stillValid) {
                        root.selectedSessionName = list[0].name;
                        root.selectedSessionExec = list[0].exec;
                    }
                }
            }
        }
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
        onTriggered: root.powerMenuOpen = false
    }

    Process {
        id: powerProc
    }

    Timer {
        id: launchTimer
        interval: 260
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

    // Theme-aware concave quarter-circle fillet for smooth curved inner corners & edge S-curves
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
        property color strokeColor: "#1B212A"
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
    component WhitePill: Rectangle {
        color: root.themePillBg
        antialiasing: true
        border.width: 1
        border.color: root.themePillBorder
    }

    // Avatar badge: Arcade-OS logo for guest ("arcade"), crisp vector user silhouette for other accounts
    component UserAvatar: Rectangle {
        id: avatarRoot
        property bool isGuest: true
        property real size: 34
        property string username: root.selectedUser
        readonly property string avatarPath: (!isGuest && username && root.userAvatars[username]) ? root.userAvatars[username] : ""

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
            visible: !avatarRoot.isGuest && avatarRoot.avatarPath !== "" && status === Image.Ready
            anchors.fill: parent
            source: avatarRoot.avatarPath ? ("file://" + avatarRoot.avatarPath) : ""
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
                ? "file:///etc/arcade-candy/greetd/assets/arcade-logo-dark.png"
                : "file:///etc/arcade-candy/greetd/assets/arcade-logo-light.png"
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

        VectorIcon {
            anchors.centerIn: parent
            visible: !avatarRoot.isGuest && !customAvatarImg.visible
            iconSize: avatarRoot.size * 0.56
            strokeColor: root.isDarkTheme ? "#E2E8F0" : "#334155"
            svgPath: "M20 21 L20 19 A4 4 0 0 0 16 15 L8 15 A4 4 0 0 0 4 19 L4 21 M12 11 A4 4 0 1 0 12 3 A4 4 0 1 0 12 11"
        }

        Text {
            anchors.centerIn: parent
            visible: avatarRoot.isGuest && arcadeLogoImg.status !== Image.Ready
            text: "A"
            color: root.isDarkTheme ? "#F8FAFC" : "#1E293B"
            font.family: root.uiFont
            font.pixelSize: avatarRoot.size * 0.52
            font.weight: Font.Bold
        }
    }

    // Reusable macOS-style circular solid white bottom action button
    component MacActionBtn: Column {
        id: actionBtnRoot
        required property string label
        required property string svgPath
        signal clicked()

        spacing: 7

        WhitePill {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 44
            height: 44
            radius: 22
            color: actionMouse.containsMouse ? root.themePillHover : root.themePillBg

            VectorIcon {
                anchors.centerIn: parent
                iconSize: 19
                strokeColor: root.themeText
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
            color: "#FFFFFF"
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
            readonly property string currentCredit: unsplashBg.status === Image.Ready ? root.activeCredit : "Arcade Candy · Local Wallpaper"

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
                duration: 260
                easing.type: Easing.OutCubic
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
                    if (root.sessionPickerOpen && !sessionsProc.running)
                        sessionsProc.running = true;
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

            // Fullscreen sharp wallpaper layer (stays opaque during launch so no black fade precedes session handoff)
            Item {
                id: bgLayer
                anchors.fill: parent
                opacity: root.launching ? 1.0 : win.enterProgress
                scale: root.launching ? 1.04 : (1.0 + (1.0 - win.enterProgress) * 0.04)
                Behavior on scale { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }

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

                // Subtle dark scrim when password/session screen is open (lifts smoothly on launch)
                Rectangle {
                    anchors.fill: parent
                    color: root.launching ? "#00000000" : (root.unlockOpen ? "#52000000" : "#1A000000")
                    Behavior on color { ColorAnimation { duration: 260; easing.type: Easing.OutCubic } }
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

            // Top-right solid black edge-docked Status Bar (expands smoothly with curved edges for time)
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
                    id: statusRow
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
                        svgPath: root.audioMuted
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

            // 1. CENTER PASSWORD ENTRY VIEW
            Column {
                id: centerPasswordArea
                visible: win.isPrimary && opacity > 0.01
                opacity: (root.unlockOpen && !root.sessionPickerOpen) ? win.enterProgress : 0
                scale: root.launching ? 1.06 : ((root.unlockOpen && !root.sessionPickerOpen) ? 1.0 : 0.96)
                width: 420
                anchors.centerIn: parent
                anchors.verticalCenterOffset: 32
                spacing: 16
                z: 15

                Behavior on opacity { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
                Behavior on scale { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }

                property real shakeT: 1
                readonly property real shakeX: 16 * Math.exp(-4 * shakeT) * Math.sin(shakeT * 7 * Math.PI)
                transform: Translate {
                    x: centerPasswordArea.shakeX
                    y: root.launching ? -18 : ((root.unlockOpen && !root.sessionPickerOpen) ? 0 : win.height * 0.16)
                    Behavior on y { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }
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

                // Centered solid white password pill with '>' submit button
                Item {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 280
                    height: 46

                    WhitePill {
                        id: passPillBox
                        anchors.fill: parent
                        radius: 23
                        color: root.errorText.length > 0 ? (root.isDarkTheme ? "#3B181E" : "#FEF2F2") : root.themePillBg
                        border.width: root.errorText.length > 0 ? 1.5 : 1
                        border.color: root.errorText.length > 0 ? "#EF4444" : root.themePillBorder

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
                                placeholderTextColor: root.themeMutedText
                                color: root.showPassword ? root.themeText : "transparent"
                                cursorVisible: root.showPassword || text.length === 0
                                selectionColor: root.isDarkTheme ? "#44FFFFFF" : "#331B212A"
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

                                                Rectangle {
                                                    anchors.centerIn: parent
                                                    visible: shapeItem.index % 4 !== 3
                                                    width: (shapeItem.index % 4 === 2) ? 7.5 : 8.5
                                                    height: (shapeItem.index % 4 === 2) ? 7.5 : 8.5
                                                    radius: (shapeItem.index % 4 === 0) ? 4.25 : ((shapeItem.index % 4 === 1) ? 2 : 1.5)
                                                    rotation: (shapeItem.index % 4 === 2) ? 45 : 0
                                                    color: root.themeText
                                                    antialiasing: true
                                                }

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

                    WhitePill {
                        anchors.left: passPillBox.right
                        anchors.leftMargin: 12
                        anchors.verticalCenter: passPillBox.verticalCenter
                        width: 46
                        height: 46
                        radius: 23
                        color: submitMouse.containsMouse ? root.themePillHover : root.themePillBg

                        VectorIcon {
                            anchors.centerIn: parent
                            visible: !root.busy
                            iconSize: 18
                            strokeColor: root.themeText
                            svgPath: "M9 18 L15 12 L9 6"
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: root.busy
                            text: "…"
                            color: root.themeText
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
                WhitePill {
                    visible: root.capsLockOn
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: capsRow.implicitWidth + 22
                    height: 28
                    radius: 14
                    color: "#FEF3C7"
                    border.color: "#F59E0B"

                    Row {
                        id: capsRow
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
                    visible: root.errorText.length > 0 || root.busy
                    text: root.errorText.length > 0 ? root.errorText : "Signing in…"
                    color: root.errorText.length > 0 ? "#FECACA" : "#FFFFFF"
                    font.family: root.uiFont
                    font.pixelSize: 13
                    font.weight: Font.Medium
                    style: Text.Raised
                    styleColor: "#55000000"
                }
            }

            // Bottom-edge liquid-expanding Action Dock on Password & Session Picker Screens
            Item {
                id: bottomActionDock
                visible: win.isPrimary && height > 1
                z: 29
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 8
                anchors.horizontalCenter: parent.horizontalCenter
                width: bottomDockRow.implicitWidth + 28
                height: root.unlockOpen ? 58 : 0
                opacity: root.unlockOpen ? win.enterProgress : 0

                Behavior on height { NumberAnimation { duration: 380; easing.type: Easing.OutBack; easing.overshoot: 0.75 } }
                Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

                // Liquid-scaling S-curve fillets where the dock swells out of the bottom edge
                CornerFillet {
                    anchors.bottom: parent.bottom
                    anchors.right: parent.left
                    filletSize: 16 * Math.min(1, bottomActionDock.height / 36.0)
                    rotation: 180
                    visible: filletSize > 0.5
                }
                CornerFillet {
                    anchors.bottom: parent.bottom
                    anchors.left: parent.right
                    filletSize: 16 * Math.min(1, bottomActionDock.height / 36.0)
                    rotation: 270
                    visible: filletSize > 0.5
                }

                Item {
                    anchors.fill: parent
                    clip: true

                    Rectangle {
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: -24
                        radius: 24
                        antialiasing: true
                        color: root.themeSurface
                    }

                    Row {
                        id: bottomDockRow
                        anchors.centerIn: parent
                        spacing: 8

                        Repeater {
                            model: [
                                { key: "power", label: "Shut Down", svg: "M18.36 6.64 A9 9 0 1 1 5.64 6.64 M12 2 L12 12", isCancel: false },
                                { key: "restart", label: "Restart", svg: "M23 4 L23 10 L17 10 M20.49 15 A9 9 0 1 1 18.37 5.64 L23 10", isCancel: false },
                                { key: "switch", label: "Switch Session", svg: "M17 21 L17 19 A4 4 0 0 0 13 15 L5 15 A4 4 0 0 0 1 19 L1 21 M9 11 A4 4 0 1 0 9 3 A4 4 0 1 0 9 11 M23 21 L23 19 A4 4 0 0 0 20 15.13 M16 3.13 A4 4 0 0 1 16 10.87", isCancel: false },
                                { key: "cancel", label: "Cancel", svg: "M18 6 L6 18 M6 6 L18 18", isCancel: true }
                            ]
                            delegate: Rectangle {
                                id: dockActionItem
                                required property var modelData
                                visible: !root.sessionPickerOpen || dockActionItem.modelData.key !== "switch"
                                width: dockItemRow.implicitWidth + 24
                                height: 38
                                radius: 13
                                antialiasing: true
                                color: {
                                    if (dockActionItem.modelData.isCancel) {
                                        if (root.isDarkTheme)
                                            return dockMouse.containsMouse ? "#561E27" : "#3B181E";
                                        return dockMouse.containsMouse ? "#FECACA" : "#FEE2E2";
                                    }
                                    if (root.isDarkTheme)
                                        return dockMouse.containsMouse ? "#252A36" : "#161922";
                                    return dockMouse.containsMouse ? "#E8ECF2" : "#F4F5F7";
                                }

                                Row {
                                    id: dockItemRow
                                    anchors.centerIn: parent
                                    spacing: 8

                                    VectorIcon {
                                        anchors.verticalCenter: parent.verticalCenter
                                        iconSize: 16
                                        strokeColor: {
                                            if (dockActionItem.modelData.isCancel)
                                                return root.isDarkTheme ? "#FF8E9C" : "#DC2626";
                                            return root.themeText;
                                        }
                                        svgPath: dockActionItem.modelData.svg
                                    }

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: (dockActionItem.modelData.key === "cancel" && root.sessionPickerOpen) ? "Back" : dockActionItem.modelData.label
                                        color: {
                                            if (dockActionItem.modelData.isCancel)
                                                return root.isDarkTheme ? "#FF8E9C" : "#DC2626";
                                            return root.themeText;
                                        }
                                        font.family: root.uiFont
                                        font.pixelSize: 12
                                        font.weight: Font.Medium
                                    }
                                }

                                MouseArea {
                                    id: dockMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (dockActionItem.modelData.key === "power") {
                                            powerProc.command = ["systemctl", "poweroff"];
                                            powerProc.running = true;
                                        } else if (dockActionItem.modelData.key === "restart") {
                                            powerProc.command = ["systemctl", "reboot"];
                                            powerProc.running = true;
                                        } else if (dockActionItem.modelData.key === "switch") {
                                            root.newSessionMode = false;
                                            root.sessionPickerOpen = true;
                                        } else if (dockActionItem.modelData.key === "cancel") {
                                            if (root.sessionPickerOpen) {
                                                root.newSessionMode = false;
                                                root.sessionPickerOpen = false;
                                            } else {
                                                passField.text = "";
                                                root.errorText = "";
                                                root.unlockOpen = false;
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // 2. FULLSCREEN MACOS-STYLE SESSION / USER PICKER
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
                                        border.color: "#FFFFFF"
                                    }

                                    UserAvatar {
                                        anchors.centerIn: parent
                                        size: 80
                                        isGuest: pickerUserCol.isGuest
                                        username: modelData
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

                        // '+' Circle to start a new custom user session
                        Column {
                            spacing: 10

                            Item {
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: 88
                                height: 88

                                WhitePill {
                                    anchors.centerIn: parent
                                    width: 80
                                    height: 80
                                    radius: 40
                                    color: newSessMouse.containsMouse ? root.themePillHover : root.themePillBg
                                    border.width: root.newSessionMode ? 2 : 1
                                    border.color: root.newSessionMode ? root.themeText : root.themePillBorder
                                    scale: newSessMouse.containsMouse ? 1.05 : 1.0
                                    Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

                                    VectorIcon {
                                        anchors.centerIn: parent
                                        iconSize: 28
                                        strokeColor: root.themeText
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
                    WhitePill {
                        visible: root.newSessionMode
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 280
                        height: 44
                        radius: 22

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
                                placeholderTextColor: root.themeMutedText
                                color: root.themeText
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
                                color: newGoMouse.containsMouse ? root.themePillHover : root.themePillSubtle
                                VectorIcon {
                                    anchors.centerIn: parent
                                    iconSize: 15
                                    strokeColor: root.themeText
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

                    // Available Desktop Sessions selector (sleek theme-aware segmented pill bar)
                    Column {
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 10

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "Desktop Session"
                            color: "#E6FFFFFF"
                            font.family: root.uiFont
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                            style: Text.Raised
                            styleColor: "#66000000"
                        }

                        Rectangle {
                            id: sessionBar
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: sessRow.implicitWidth + 12
                            height: 46
                            radius: 23
                            color: root.themeSurface
                            border.width: 1
                            border.color: root.themePillBorder
                            antialiasing: true

                            property real activePillX: 0
                            property real activePillW: 0

                            function syncActivePill() {
                                for (let i = 0; i < sessRepeater.count; i++) {
                                    const item = sessRepeater.itemAt(i);
                                    if (item && item.objectName === root.selectedSessionName) {
                                        activePillX = item.x + 6;
                                        activePillW = item.width;
                                        return;
                                    }
                                }
                            }

                            // Smoothly sliding active selection pill
                            Rectangle {
                                id: activeSessionPill
                                visible: sessionBar.activePillW > 0
                                x: sessionBar.activePillX
                                y: 6
                                width: sessionBar.activePillW
                                height: 34
                                radius: 17
                                antialiasing: true
                                color: root.isDarkTheme ? "#232938" : "#EEF2F7"

                                Behavior on x { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                                Behavior on width { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                            }

                            Row {
                                id: sessRow
                                anchors.centerIn: parent
                                spacing: 6

                                Repeater {
                                    id: sessRepeater
                                    model: root.availableSessions
                                    onItemAdded: sessionBar.syncActivePill()
                                    onItemRemoved: sessionBar.syncActivePill()

                                    delegate: Rectangle {
                                        id: sessItem
                                        required property var modelData
                                        objectName: modelData.name
                                        readonly property bool active: root.selectedSessionName === modelData.name
                                        width: sessContentRow.implicitWidth + 24
                                        height: 34
                                        radius: 17
                                        antialiasing: true
                                        color: (!sessItem.active && sessMouse.containsMouse)
                                            ? (root.isDarkTheme ? "#1B202C" : "#F5F7FA")
                                            : "transparent"

                                        onActiveChanged: {
                                            if (active)
                                                sessionBar.syncActivePill();
                                        }
                                        Component.onCompleted: {
                                            if (active)
                                                sessionBar.syncActivePill();
                                        }

                                        Behavior on color { ColorAnimation { duration: 160 } }

                                        Row {
                                            id: sessContentRow
                                            anchors.centerIn: parent
                                            spacing: 7

                                            Rectangle {
                                                width: sessItem.active ? 7 : 0
                                                height: 7
                                                radius: 3.5
                                                opacity: sessItem.active ? 1 : 0
                                                anchors.verticalCenter: parent.verticalCenter
                                                color: "#00B8D4"

                                                Behavior on width { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                                                Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                                            }

                                            Text {
                                                anchors.verticalCenter: parent.verticalCenter
                                                text: sessItem.modelData.name
                                                color: sessItem.active ? root.themeText : root.themeMutedText
                                                font.family: root.uiFont
                                                font.pixelSize: 12
                                                font.weight: sessItem.active ? Font.DemiBold : Font.Medium

                                                Behavior on color { ColorAnimation { duration: 180 } }
                                            }
                                        }

                                        MouseArea {
                                            id: sessMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                root.selectedSessionName = sessItem.modelData.name;
                                                root.selectedSessionExec = sessItem.modelData.exec;
                                                sessionBar.syncActivePill();
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // 3. IDLE BOTTOM-CENTER SOLID WHITE USER PILL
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

                WhitePill {
                    id: userPill
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 6 + 40 + 12 + idleUserName.implicitWidth + 20
                    height: 52
                    radius: 26
                    color: userPillMouse.containsMouse ? root.themePillHover : root.themePillBg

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

            // Bottom-left solid white Image Credit pill
            WhitePill {
                visible: win.isPrimary
                anchors.left: parent.left
                anchors.bottom: parent.bottom
                anchors.leftMargin: 22
                anchors.bottomMargin: 22
                width: creditRow.implicitWidth + 22
                height: 28
                radius: 14
                opacity: win.enterProgress
                z: 15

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
                        text: win.currentCredit
                        color: root.themeText
                        font.family: root.uiFont
                        font.pixelSize: 11
                        font.weight: Font.Medium
                    }
                }
            }

            // Solid black outer page border frame with smooth curved inner corners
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
                visible: win.isPrimary && width > 1
                z: 29
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.rightMargin: 8
                anchors.bottomMargin: 20
                width: root.unlockOpen ? 0 : (root.powerMenuOpen ? 168 : 48)
                height: root.unlockOpen ? 46 : (root.powerMenuOpen ? 112 : 46)
                opacity: root.unlockOpen ? 0 : win.enterProgress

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
                                { label: "Power Off", svg: "M18.36 6.64 A9 9 0 1 1 5.64 6.64 M12 2 L12 12", command: ["systemctl", "poweroff"], accent: true },
                                { label: "Restart", svg: "M23 4 L23 10 L17 10 M20.49 15 A9 9 0 1 1 18.37 5.64 L23 10", command: ["systemctl", "reboot"], accent: false }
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
