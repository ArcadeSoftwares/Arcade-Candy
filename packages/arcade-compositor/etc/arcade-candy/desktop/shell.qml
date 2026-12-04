import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import Quickshell.Wayland

ShellRoot {
    id: root

    // Theme detection matching lockscreen & greeter (light by default, dark when gsettings prefers dark)
    property bool isDarkTheme: false
    readonly property color themeSurface: isDarkTheme ? "#0B0D12" : "#FFFFFF"
    readonly property color themeSurfaceBorder: isDarkTheme ? "#222734" : "#E5E7EB"
    readonly property color themePillBg: isDarkTheme ? "#1C212C" : "#F3F4F6"
    readonly property color themePillHover: isDarkTheme ? "#282F3E" : "#E5E7EB"
    readonly property color themeTextPrimary: isDarkTheme ? "#F8FAFC" : "#111827"
    readonly property color themeTextMuted: isDarkTheme ? "#9CA3AF" : "#4B5563"
    readonly property color themeAccent: "#00B8D4"

    // Resizable dock icon size (scroll wheel over dock adjusts between 30 and 56 px)
    property int dockIconSize: 38

    // Desktop icons state (~/Desktop)
    property var desktopEntries: []
    property string selectedDesktopPath: ""

    // Top bar live system metrics
    property string cpuText: "0%"
    property string cpuDetailText: "0%"
    property int brightnessPct: 100
    property bool hasBrightness: false
    property string netLabel: "Offline"
    property string netDetail: "No connection"
    property bool wifiUp: false
    property bool ethUp: false
    property bool powerExpanded: false

    readonly property var audioSink: Pipewire.defaultAudioSink
    readonly property bool hasBattery: UPower.displayDevice.isLaptopBattery
    readonly property int batteryPct: Math.round((UPower.displayDevice.percentage || 0) * 100)
    readonly property bool batteryCharging: UPower.displayDevice.state === UPowerDeviceState.Charging || UPower.displayDevice.state === UPowerDeviceState.FullyCharged
    readonly property int volPct: audioSink && audioSink.audio ? Math.round((audioSink.audio.volume || 0) * 100) : 0
    readonly property bool volMuted: audioSink && audioSink.audio ? Boolean(audioSink.audio.muted) : false

    PwObjectTracker {
        objects: root.audioSink ? [root.audioSink] : []
    }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    property var pinnedApps: []
    readonly property var liveToplevels: ToplevelManager.toplevels.values
    readonly property var dockItems: buildDockItems(pinnedApps, liveToplevels)

    // Poll gsettings theme every 10s
    Process {
        id: themeProc
        command: ["sh", "-c", "if command -v gsettings >/dev/null 2>&1 && gsettings get org.gnome.desktop.interface color-scheme 2>/dev/null | grep -qi 'dark'; then echo 1; else echo 0; fi"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.isDarkTheme = (text.trim() === "1");
            }
        }
    }

    Timer {
        running: true
        repeat: true
        triggeredOnStart: true
        interval: 10000
        onTriggered: {
            if (!themeProc.running)
                themeProc.running = true;
        }
    }

    // Poll CPU, brightness, and network status for top bar
    Process {
        id: sysStatsProc
        command: [
            "sh", "-c",
            "cpu_line=$(head -n1 /proc/stat); set -- $cpu_line; tot=$(( $2+$3+$4+$5+$6+$7+$8 )); idle=$5; " +
            "used_pct=$(awk '/cpu /{printf \"%d\", ($2+$4)*100/($2+$4+$5)}' /proc/stat 2>/dev/null || echo 0); " +
            "freq=$(awk -F: '/cpu MHz/{printf \"%.2fGHz\", $2/1000; exit}' /proc/cpuinfo 2>/dev/null || echo ''); " +
            "mem=$(free -m 2>/dev/null | awk '/Mem:/{printf \"%d%%\", $3*100/$2}'); " +
            "bri=-1; if command -v brightnessctl >/dev/null 2>&1; then bri=$(brightnessctl -m 2>/dev/null | cut -d, -f4 | tr -d '%'); fi; " +
            "wifi=0; eth=0; ssid=''; " +
            "for d in /sys/class/net/*; do " +
            "  [ -d \"$d/wireless\" ] && [ \"$(cat \"$d/operstate\" 2>/dev/null)\" = \"up\" ] && wifi=1; " +
            "  [ ! -d \"$d/wireless\" ] && [ \"$(basename \"$d\")\" != \"lo\" ] && [ \"$(cat \"$d/operstate\" 2>/dev/null)\" = \"up\" ] && eth=1; " +
            "done; " +
            "if [ \"$wifi\" = \"1\" ] && command -v iwgetid >/dev/null 2>&1; then ssid=$(iwgetid -r 2>/dev/null); fi; " +
            "echo \"${used_pct}|${freq}|${mem}|${bri}|${wifi}|${eth}|${ssid}\""
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const p = text.trim().split("|");
                if (p.length < 6) return;
                root.cpuText = (p[0] || "0") + "%";
                const freq = p[1] ? (p[1] + " · ") : "";
                const mem = p[2] ? (" · RAM " + p[2]) : "";
                root.cpuDetailText = freq + (p[0] || "0") + "%" + mem;
                const b = parseInt(p[3], 10);
                if (!isNaN(b) && b >= 0) {
                    root.hasBrightness = true;
                    root.brightnessPct = b;
                } else {
                    root.hasBrightness = false;
                }
                root.wifiUp = p[4] === "1";
                root.ethUp = p[5] === "1";
                const ssid = (p[6] || "").trim();
                if (root.wifiUp) {
                    root.netLabel = ssid.length > 0 ? ssid : "Wi-Fi";
                    root.netDetail = ssid.length > 0 ? ("Wi-Fi · " + ssid) : "Wi-Fi Connected";
                } else if (root.ethUp) {
                    root.netLabel = "Wired";
                    root.netDetail = "Ethernet Connected";
                } else {
                    root.netLabel = "Offline";
                    root.netDetail = "Disconnected";
                }
            }
        }
    }

    Timer {
        running: true
        repeat: true
        triggeredOnStart: true
        interval: 3000
        onTriggered: {
            if (!sysStatsProc.running)
                sysStatsProc.running = true;
        }
    }

    // Poll ~/Desktop entries for Desktop Icons
    Process {
        id: desktopEntriesProc
        command: [
            "sh", "-c",
            "dir=$(xdg-user-dir DESKTOP 2>/dev/null || echo \"$HOME/Desktop\"); " +
            "[ -d \"$dir\" ] || exit 0; " +
            "for f in \"$dir\"/*; do " +
            "  [ -e \"$f\" ] || continue; " +
            "  base=$(basename \"$f\"); " +
            "  [ \"${base#.}\" != \"$base\" ] && continue; " +
            "  kind='file'; " +
            "  label=\"$base\"; " +
            "  if [ -d \"$f\" ]; then kind='dir'; " +
            "  elif [ \"${base%.desktop}\" != \"$base\" ]; then " +
            "    kind='app'; " +
            "    dname=$(grep -m1 '^Name=' \"$f\" | cut -d= -f2-); " +
            "    [ -n \"$dname\" ] && label=\"$dname\"; " +
            "  fi; " +
            "  printf '%s\\t%s\\t%s\\n' \"$kind\" \"$label\" \"$f\"; " +
            "done"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n");
                const list = [];
                for (let i = 0; i < lines.length; i++) {
                    const line = lines[i].trim();
                    if (!line) continue;
                    const p = line.split("\t");
                    if (p.length < 3) continue;
                    list.push({
                        kind: p[0],
                        label: p[1],
                        path: p[2]
                    });
                }
                root.desktopEntries = list;
            }
        }
    }

    Timer {
        running: true
        repeat: true
        triggeredOnStart: true
        interval: 4000
        onTriggered: {
            if (!desktopEntriesProc.running)
                desktopEntriesProc.running = true;
        }
    }

    // Discover installed pinned apps and resolve icon paths
    Process {
        id: pinnedAppsProc
        command: [
            "sh", "-c",
            "for entry in 'org.gnome.Console|kgx|Terminal|utilities-terminal' 'org.gnome.Nautilus|nautilus|Files|system-file-manager' 'thunar|thunar|Files|system-file-manager' 'dolphin|dolphin|Files|system-file-manager' 'firefox|firefox|Firefox|firefox' 'chromium|chromium|Chromium|chromium' 'org.gnome.Settings|gnome-control-center|Settings|preferences-system'; do " +
            "  IFS='|' read -r cls bin name iconName <<EOF\n$entry\nEOF\n" +
            "  if command -v \"$bin\" >/dev/null 2>&1; then " +
            "    iconPath=''; " +
            "    for dir in /usr/share/icons/hicolor/48x48/apps /usr/share/icons/hicolor/64x64/apps /usr/share/icons/hicolor/scalable/apps /usr/share/icons/Adwaita/scalable/apps /usr/share/icons/Adwaita/48x48/apps /usr/share/pixmaps; do " +
            "      for ext in png svg; do " +
            "        if [ -f \"$dir/$iconName.$ext\" ]; then iconPath=\"$dir/$iconName.$ext\"; break 2; fi; " +
            "      done; " +
            "    done; " +
            "    echo \"$cls|$bin|$name|$iconPath\"; " +
            "  fi; " +
            "done"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n");
                const list = [];
                const seenNames = {};
                for (let i = 0; i < lines.length; i++) {
                    const line = lines[i].trim();
                    if (!line) continue;
                    const p = line.split("|");
                    if (p.length < 3) continue;
                    const label = p[2];
                    if (seenNames[label]) continue;
                    seenNames[label] = true;
                    list.push({
                        appClass: p[0],
                        execCmd: p[1],
                        title: label,
                        iconPath: p[3] || ""
                    });
                }
                if (list.length === 0) {
                    list.push({ appClass: "org.gnome.Console", execCmd: "kgx", title: "Terminal", iconPath: "" });
                }
                // Always pin Firefox in the dock
                let hasFirefox = false;
                for (let k = 0; k < list.length; k++) {
                    if (list[k].execCmd === "firefox") {
                        hasFirefox = true;
                        break;
                    }
                }
                if (!hasFirefox) {
                    list.push({ appClass: "firefox", execCmd: "firefox", title: "Firefox", iconPath: "" });
                }
                root.pinnedApps = list;
            }
        }
        Component.onCompleted: running = true
    }

    function fallbackSvgForApp(appClass, title) {
        const key = (appClass + " " + title).toLowerCase();
        if (key.indexOf("console") !== -1 || key.indexOf("kgx") !== -1 || key.indexOf("term") !== -1 || key.indexOf("kitty") !== -1 || key.indexOf("alacritty") !== -1)
            return "M 4 17 L 10 11 L 4 5 M 12 19 L 20 19";
        if (key.indexOf("nautilus") !== -1 || key.indexOf("thunar") !== -1 || key.indexOf("dolphin") !== -1 || key.indexOf("files") !== -1)
            return "M 3 7 L 3 19 L 21 19 L 21 9 L 12 9 L 10 7 Z";
        if (key.indexOf("firefox") !== -1 || key.indexOf("chrom") !== -1 || key.indexOf("browser") !== -1)
            return "M 12 3 A 9 9 0 1 0 12 21 A 9 9 0 1 0 12 3 M 3 12 L 21 12 M 12 3 A 14 14 0 0 1 12 21 M 12 3 A 14 14 0 0 0 12 21";
        if (key.indexOf("setting") !== -1 || key.indexOf("control") !== -1)
            return "M 12 8 A 4 4 0 1 0 12 16 A 4 4 0 1 0 12 8 M 12 2 L 12 5 M 12 19 L 12 22 M 2 12 L 5 12 M 19 12 L 22 12";
        if (key.indexOf("calamares") !== -1)
            return "M 12 3 L 12 15 M 7 10 L 12 15 L 17 10 M 4 19 L 20 19";
        return "M 4 5 L 20 5 L 20 19 L 4 19 Z M 4 9 L 20 9";
    }

    function openDesktopEntry(entry) {
        if (!entry || !entry.path)
            return;
        if (entry.kind === "app") {
            Quickshell.execDetached(["sh", "-c", "gtk-launch \"$(basename \"" + entry.path + "\")\" >/dev/null 2>&1 || xdg-open \"" + entry.path + "\" >/dev/null 2>&1 &"]);
        } else {
            Quickshell.execDetached(["sh", "-c", "xdg-open \"" + entry.path + "\" >/dev/null 2>&1 &"]);
        }
    }

    function buildDockItems(pinned, toplevels) {
        const items = [];
        const matched = [];
        const tls = toplevels || [];

        // 1. Pinned apps (attach live Wayland toplevel if open)
        for (let i = 0; i < pinned.length; i++) {
            const p = pinned[i];
            let found = null;
            for (let j = 0; j < tls.length; j++) {
                const tl = tls[j];
                if (!tl || matched.indexOf(tl) !== -1) continue;
                const appId = (tl.appId || "").toLowerCase();
                const tlTitle = (tl.title || "").toLowerCase();
                const pClass = p.appClass.toLowerCase();
                const pBin = p.execCmd.toLowerCase();
                const pTitle = p.title.toLowerCase();
                if (appId === pClass || appId.indexOf(pBin) !== -1 || (appId.length > 2 && pClass.indexOf(appId) !== -1) || (pTitle.length > 2 && tlTitle.indexOf(pTitle) !== -1)) {
                    found = tl;
                    matched.push(tl);
                    break;
                }
            }
            items.push({
                toplevel: found,
                appClass: found ? (found.appId || p.appClass) : p.appClass,
                title: found ? (found.title || p.title) : p.title,
                execCmd: p.execCmd,
                iconPath: p.iconPath
            });
        }

        // 2. Any other open/minimized Wayland windows not in pinnedApps
        for (let j = 0; j < tls.length; j++) {
            const tl = tls[j];
            if (!tl || matched.indexOf(tl) !== -1) continue;
            items.push({
                toplevel: tl,
                appClass: tl.appId || "Window",
                title: tl.title || tl.appId || "Window",
                execCmd: "",
                iconPath: ""
            });
        }

        return items;
    }

    function handleDockClick(item) {
        if (!item) return;
        const tl = item.toplevel;
        if (!tl) {
            if (item.execCmd)
                Quickshell.execDetached(["sh", "-c", "nohup " + item.execCmd + " >/dev/null 2>&1 &"]);
            return;
        }
        if (tl.minimized) {
            tl.minimized = false;
            tl.activate();
        } else if (tl.activated) {
            tl.minimized = true;
        } else {
            tl.activate();
        }
    }

    component VectorIcon: Item {
        id: vIcon
        required property string svgPath
        property real iconSize: 20
        property color strokeColor: root.themeTextPrimary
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

    Variants {
        model: Quickshell.screens

        Scope {
            id: screenScope
            required property var modelData
            readonly property bool isPrimary: modelData === Quickshell.screens[0]

            // Solid Top Bar with smooth hover-expanding pills (Left: Power/Time/Lock, Center: Windows, Right: Metrics)
            PanelWindow {
                id: topBarWindow
                visible: screenScope.isPrimary
                screen: screenScope.modelData
                color: "transparent"
                WlrLayershell.layer: WlrLayer.Top
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
                exclusionMode: ExclusionMode.Auto
                exclusiveZone: 40
                implicitHeight: 40
                anchors { top: true; left: true; right: true }

                Item {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    anchors.topMargin: 6

                    // LEFT CLUSTER: Power + Time/Date + Lock
                    Row {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6

                        // Accent Power Pill (expands smoothly on hover to show Lock / Reboot / Off)
                        Rectangle {
                            id: topPowerPill
                            height: 28
                            width: topPowerRow.implicitWidth + 16
                            radius: 14
                            color: root.powerExpanded ? root.themeSurface : "#2563EB"
                            border.width: root.powerExpanded ? 1 : 0
                            border.color: root.themeSurfaceBorder
                            clip: true

                            Behavior on width { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                            Behavior on color { ColorAnimation { duration: 160 } }

                            Timer {
                                id: powerCollapseTimer
                                interval: 140
                                onTriggered: {
                                    if (!powerHoverHandler.hovered)
                                        root.powerExpanded = false;
                                }
                            }

                            HoverHandler {
                                id: powerHoverHandler
                                onHoveredChanged: {
                                    if (hovered) {
                                        powerCollapseTimer.stop();
                                        root.powerExpanded = true;
                                    } else {
                                        powerCollapseTimer.restart();
                                    }
                                }
                            }

                            Row {
                                id: topPowerRow
                                anchors.left: parent.left
                                anchors.leftMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 6

                                Rectangle {
                                    width: 20
                                    height: 20
                                    radius: 10
                                    color: "#2563EB"
                                    anchors.verticalCenter: parent.verticalCenter

                                    VectorIcon {
                                        anchors.centerIn: parent
                                        iconSize: 13
                                        strokeColor: "#FFFFFF"
                                        svgPath: "M18.36 6.64 A9 9 0 1 1 5.64 6.64 M12 2 L12 12"
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.powerExpanded = !root.powerExpanded
                                    }
                                }

                                Row {
                                    visible: root.powerExpanded
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 4

                                    Rectangle {
                                        width: lockLbl.implicitWidth + 14
                                        height: 22
                                        radius: 11
                                        color: lockBtnM.containsMouse ? root.themePillHover : root.themePillBg
                                        Text {
                                            id: lockLbl
                                            anchors.centerIn: parent
                                            text: "Lock"
                                            color: root.themeTextPrimary
                                            font.family: "Inter"
                                            font.pixelSize: 11
                                            font.weight: Font.Medium
                                        }
                                        MouseArea {
                                            id: lockBtnM
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                root.powerExpanded = false;
                                                Quickshell.execDetached(["sh", "-c", "qs ipc -p /etc/arcade-candy/lock/shell.qml call arcade-lock activate >/dev/null 2>&1 || ARCADE_LOCK_NOW=1 quickshell -p /etc/arcade-candy/lock/shell.qml >/dev/null 2>&1 &"]);
                                            }
                                        }
                                    }

                                    Rectangle {
                                        width: sessLbl.implicitWidth + 14
                                        height: 22
                                        radius: 11
                                        color: sessBtnM.containsMouse ? root.themePillHover : root.themePillBg
                                        Text {
                                            id: sessLbl
                                            anchors.centerIn: parent
                                            text: "Change Session"
                                            color: root.themeTextPrimary
                                            font.family: "Inter"
                                            font.pixelSize: 11
                                            font.weight: Font.Medium
                                        }
                                        MouseArea {
                                            id: sessBtnM
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                root.powerExpanded = false;
                                                Quickshell.execDetached(["sh", "-c", "loginctl terminate-session \"${XDG_SESSION_ID}\" >/dev/null 2>&1 || pkill -TERM wayfire"]);
                                            }
                                        }
                                    }

                                    Rectangle {
                                        width: rebLbl.implicitWidth + 14
                                        height: 22
                                        radius: 11
                                        color: rebBtnM.containsMouse ? root.themePillHover : root.themePillBg
                                        Text {
                                            id: rebLbl
                                            anchors.centerIn: parent
                                            text: "Restart"
                                            color: root.themeTextPrimary
                                            font.family: "Inter"
                                            font.pixelSize: 11
                                            font.weight: Font.Medium
                                        }
                                        MouseArea {
                                            id: rebBtnM
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: Quickshell.execDetached(["systemctl", "reboot"])
                                        }
                                    }

                                    Rectangle {
                                        width: offLbl.implicitWidth + 14
                                        height: 22
                                        radius: 11
                                        color: offBtnM.containsMouse ? (root.isDarkTheme ? "#561E27" : "#FECACA") : (root.isDarkTheme ? "#3B181E" : "#FEE2E2")
                                        Text {
                                            id: offLbl
                                            anchors.centerIn: parent
                                            text: "Shut Down"
                                            color: root.isDarkTheme ? "#FF8E9C" : "#DC2626"
                                            font.family: "Inter"
                                            font.pixelSize: 11
                                            font.weight: Font.Medium
                                        }
                                        MouseArea {
                                            id: offBtnM
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: Quickshell.execDetached(["systemctl", "poweroff"])
                                        }
                                    }
                                }
                            }
                        }

                        // Time Pill (expands smoothly on hover to include full date)
                        Rectangle {
                            height: 28
                            width: topClockText.implicitWidth + 20
                            radius: 14
                            color: topClockMouse.containsMouse ? root.themePillHover : root.themeSurface
                            border.width: 1
                            border.color: root.themeSurfaceBorder
                            clip: true

                            Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                            Behavior on color { ColorAnimation { duration: 150 } }

                            Text {
                                id: topClockText
                                anchors.centerIn: parent
                                text: topClockMouse.containsMouse
                                    ? Qt.formatDate(clock.date, "ddd, MMM d") + "  " + Qt.formatTime(clock.date, "hh:mm AP")
                                    : Qt.formatTime(clock.date, "hh:mm AP")
                                color: root.themeTextPrimary
                                font.family: "Inter"
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                            }

                            MouseArea {
                                id: topClockMouse
                                anchors.fill: parent
                                hoverEnabled: true
                            }
                        }

                        // Quick Lock Pill (expands on hover)
                        Rectangle {
                            height: 28
                            width: topLockRow.implicitWidth + 16
                            radius: 14
                            color: topLockMouse.containsMouse ? root.themePillHover : root.themeSurface
                            border.width: 1
                            border.color: root.themeSurfaceBorder
                            clip: true

                            Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                            Behavior on color { ColorAnimation { duration: 150 } }

                            Row {
                                id: topLockRow
                                anchors.left: parent.left
                                anchors.leftMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 6

                                VectorIcon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    iconSize: 13
                                    strokeColor: root.themeTextPrimary
                                    svgPath: "M 6 11 L 18 11 L 18 20 L 6 20 Z M 8 11 L 8 7 A 4 4 0 0 1 16 7 L 16 11"
                                }

                                Text {
                                    visible: topLockMouse.containsMouse
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "Lock"
                                    color: root.themeTextPrimary
                                    font.family: "Inter"
                                    font.pixelSize: 11
                                    font.weight: Font.Medium
                                }
                            }

                            MouseArea {
                                id: topLockMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Quickshell.execDetached(["sh", "-c", "qs ipc -p /etc/arcade-candy/lock/shell.qml call arcade-lock activate >/dev/null 2>&1 || ARCADE_LOCK_NOW=1 quickshell -p /etc/arcade-candy/lock/shell.qml >/dev/null 2>&1 &"])
                            }
                        }
                    }

                    // CENTER CLUSTER: Open Window / Task Pills (like 1 2 3 4 in reference bar)
                    Row {
                        anchors.centerIn: parent
                        spacing: 6

                        Repeater {
                            model: root.liveToplevels
                            delegate: Rectangle {
                                id: centerWinPill
                                required property var modelData
                                required property int index
                                readonly property bool isAct: Boolean(modelData && modelData.activated)
                                height: 28
                                width: centerWinMouse.containsMouse
                                    ? Math.min(140, centerWinRow.implicitWidth + 20)
                                    : 34
                                radius: 14
                                clip: true
                                color: isAct
                                    ? "#2563EB"
                                    : (centerWinMouse.containsMouse ? root.themePillHover : root.themeSurface)
                                border.width: isAct ? 0 : 1
                                border.color: root.themeSurfaceBorder

                                Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                                Behavior on color { ColorAnimation { duration: 150 } }

                                Row {
                                    id: centerWinRow
                                    anchors.centerIn: parent
                                    spacing: 6

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: (centerWinPill.index + 1).toString()
                                        color: centerWinPill.isAct ? "#FFFFFF" : root.themeTextPrimary
                                        font.family: "Inter"
                                        font.pixelSize: 11
                                        font.weight: Font.DemiBold
                                    }

                                    Text {
                                        visible: centerWinMouse.containsMouse
                                        width: Math.min(92, implicitWidth)
                                        elide: Text.ElideRight
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: centerWinPill.modelData ? (centerWinPill.modelData.title || centerWinPill.modelData.appId || "App") : ""
                                        color: centerWinPill.isAct ? "#FFFFFF" : root.themeTextPrimary
                                        font.family: "Inter"
                                        font.pixelSize: 11
                                        font.weight: Font.Medium
                                    }
                                }

                                MouseArea {
                                    id: centerWinMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (!centerWinPill.modelData) return;
                                        if (centerWinPill.modelData.minimized) {
                                            centerWinPill.modelData.minimized = false;
                                            centerWinPill.modelData.activate();
                                        } else {
                                            centerWinPill.modelData.activate();
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // RIGHT CLUSTER: CPU/RAM + Brightness + Volume + Battery + Wi-Fi
                    Row {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6

                        // CPU Pill (expands on hover to show Frequency & RAM)
                        Rectangle {
                            height: 28
                            width: cpuTextItem.implicitWidth + 18
                            radius: 14
                            color: cpuMouse.containsMouse ? root.themePillHover : root.themeSurface
                            border.width: 1
                            border.color: root.themeSurfaceBorder
                            clip: true

                            Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                            Behavior on color { ColorAnimation { duration: 150 } }

                            Text {
                                id: cpuTextItem
                                anchors.centerIn: parent
                                text: cpuMouse.containsMouse ? root.cpuDetailText : root.cpuText
                                color: root.themeTextPrimary
                                font.family: "Inter"
                                font.pixelSize: 11
                                font.weight: Font.Medium
                            }

                            MouseArea {
                                id: cpuMouse
                                anchors.fill: parent
                                hoverEnabled: true
                            }
                        }

                        // Brightness Pill (when available; scroll adjusts brightness)
                        Rectangle {
                            visible: root.hasBrightness
                            height: 28
                            width: briRow.implicitWidth + 16
                            radius: 14
                            color: briMouse.containsMouse ? root.themePillHover : root.themeSurface
                            border.width: 1
                            border.color: root.themeSurfaceBorder
                            clip: true

                            Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                            Behavior on color { ColorAnimation { duration: 150 } }

                            Row {
                                id: briRow
                                anchors.centerIn: parent
                                spacing: 5

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: briMouse.containsMouse ? ("Bri " + root.brightnessPct + "%") : (root.brightnessPct + "%")
                                    color: root.themeTextPrimary
                                    font.family: "Inter"
                                    font.pixelSize: 11
                                    font.weight: Font.Medium
                                }

                                VectorIcon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    iconSize: 13
                                    strokeColor: root.themeTextPrimary
                                    svgPath: "M12 7 A5 5 0 1 0 12 17 A5 5 0 1 0 12 7 M12 2 L12 4 M12 20 L12 22 M4.93 4.93 L6.34 6.34 M17.66 17.66 L19.07 19.07 M2 12 L4 12 M20 12 L22 12 M4.93 19.07 L6.34 17.66 M17.66 6.34 L19.07 4.93"
                                }
                            }

                            MouseArea {
                                id: briMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                onWheel: wheel => {
                                    const dir = wheel.angleDelta.y > 0 ? "5%+" : "5%-";
                                    Quickshell.execDetached(["brightnessctl", "set", dir]);
                                }
                            }
                        }

                        // Volume Pill (click to mute, scroll to adjust, expands on hover)
                        Rectangle {
                            height: 28
                            width: volRow.implicitWidth + 16
                            radius: 14
                            color: volMouse.containsMouse ? root.themePillHover : root.themeSurface
                            border.width: 1
                            border.color: root.themeSurfaceBorder
                            clip: true

                            Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                            Behavior on color { ColorAnimation { duration: 150 } }

                            Row {
                                id: volRow
                                anchors.centerIn: parent
                                spacing: 5

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: root.volMuted
                                        ? (volMouse.containsMouse ? "Muted" : "0%")
                                        : (volMouse.containsMouse ? ("Vol " + root.volPct + "%") : (root.volPct + "%"))
                                    color: root.themeTextPrimary
                                    font.family: "Inter"
                                    font.pixelSize: 11
                                    font.weight: Font.Medium
                                }

                                VectorIcon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    iconSize: 13
                                    strokeColor: root.themeTextPrimary
                                    svgPath: root.volMuted
                                        ? "M11 5 L6 9 L2 9 L2 15 L6 15 L11 19 Z M23 9 L17 15 M17 9 L23 15"
                                        : "M11 5 L6 9 L2 9 L2 15 L6 15 L11 19 Z M15.54 8.46 A5 5 0 0 1 15.54 15.54"
                                }
                            }

                            MouseArea {
                                id: volMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (root.audioSink && root.audioSink.audio)
                                        root.audioSink.audio.muted = !root.audioSink.audio.muted;
                                }
                                onWheel: wheel => {
                                    if (!root.audioSink || !root.audioSink.audio) return;
                                    const step = wheel.angleDelta.y > 0 ? 0.05 : -0.05;
                                    root.audioSink.audio.volume = Math.max(0, Math.min(1.0, root.audioSink.audio.volume + step));
                                }
                            }
                        }

                        // Battery Pill (when laptop battery exists; expands on hover)
                        Rectangle {
                            visible: root.hasBattery
                            height: 28
                            width: batRow.implicitWidth + 16
                            radius: 14
                            color: batMouse.containsMouse ? root.themePillHover : root.themeSurface
                            border.width: 1
                            border.color: root.themeSurfaceBorder
                            clip: true

                            Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                            Behavior on color { ColorAnimation { duration: 150 } }

                            Row {
                                id: batRow
                                anchors.centerIn: parent
                                spacing: 5

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: batMouse.containsMouse
                                        ? (root.batteryPct + "% · " + (root.batteryCharging ? "Charging" : "Battery"))
                                        : (root.batteryPct + "%")
                                    color: root.themeTextPrimary
                                    font.family: "Inter"
                                    font.pixelSize: 11
                                    font.weight: Font.Medium
                                }

                                VectorIcon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    iconSize: 13
                                    strokeColor: root.batteryCharging ? "#10B981" : root.themeTextPrimary
                                    svgPath: "M2 7 L18 7 L18 17 L2 17 Z M22 10 L22 14"
                                }
                            }

                            MouseArea {
                                id: batMouse
                                anchors.fill: parent
                                hoverEnabled: true
                            }
                        }

                        // Network Pill (Wi-Fi / Wired; expands on hover)
                        Rectangle {
                            height: 28
                            width: netRow.implicitWidth + 16
                            radius: 14
                            color: netMouse.containsMouse ? root.themePillHover : root.themeSurface
                            border.width: 1
                            border.color: root.themeSurfaceBorder
                            clip: true

                            Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                            Behavior on color { ColorAnimation { duration: 150 } }

                            Row {
                                id: netRow
                                anchors.centerIn: parent
                                spacing: 5

                                VectorIcon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    iconSize: 13
                                    strokeColor: root.themeTextPrimary
                                    svgPath: root.wifiUp
                                        ? "M5 12.55 A11 11 0 0 1 19.08 12.55 M1.42 9 A16 16 0 0 1 22.58 9 M8.53 16.11 A6 6 0 0 1 15.47 16.11 M12 20 L12.01 20"
                                        : "M12 2 A10 10 0 1 0 12 22 A10 10 0 1 0 12 2 M2 12 L22 12"
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: netMouse.containsMouse ? root.netDetail : root.netLabel
                                    color: root.themeTextPrimary
                                    font.family: "Inter"
                                    font.pixelSize: 11
                                    font.weight: Font.Medium
                                }
                            }

                            MouseArea {
                                id: netMouse
                                anchors.fill: parent
                                hoverEnabled: true
                            }
                        }
                    }
                }
            }

            // Desktop Icons Grid on Bottom layer (transparent, below all windows)
            PanelWindow {
                visible: screenScope.isPrimary && root.desktopEntries.length > 0
                screen: screenScope.modelData
                color: "transparent"
                WlrLayershell.layer: WlrLayer.Bottom
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
                exclusionMode: ExclusionMode.Ignore
                anchors { top: true; bottom: true; left: true; right: true }

                MouseArea {
                    anchors.fill: parent
                    onClicked: root.selectedDesktopPath = ""
                }

                Flow {
                    anchors.fill: parent
                    anchors.topMargin: 24
                    anchors.leftMargin: 20
                    anchors.rightMargin: 20
                    anchors.bottomMargin: 96
                    flow: Flow.TopToBottom
                    spacing: 14

                    Repeater {
                        model: root.desktopEntries

                        delegate: Rectangle {
                            id: deskDelegate
                            required property var modelData
                            readonly property bool isSelected: root.selectedDesktopPath === modelData.path
                            width: 84
                            height: 88
                            radius: 12
                            color: isSelected
                                ? "#4D00B8D4"
                                : (deskMouse.containsMouse ? "#2BFFFFFF" : "transparent")
                            border.width: isSelected ? 1 : 0
                            border.color: "#80FFFFFF"

                            Behavior on color { ColorAnimation { duration: 120 } }

                            Column {
                                anchors.centerIn: parent
                                width: 76
                                spacing: 6

                                Rectangle {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: 44
                                    height: 44
                                    radius: 12
                                    color: deskDelegate.modelData.kind === "dir" ? "#D91E293B" : "#CC111827"
                                    border.width: 1
                                    border.color: "#33FFFFFF"

                                    VectorIcon {
                                        anchors.centerIn: parent
                                        iconSize: 22
                                        strokeColor: deskDelegate.modelData.kind === "dir" ? "#38BDF8" : "#F8FAFC"
                                        fillColor: deskDelegate.modelData.kind === "dir" ? "#3338BDF8" : "transparent"
                                        svgPath: {
                                            if (deskDelegate.modelData.kind === "dir")
                                                return "M 3 7 L 3 19 L 21 19 L 21 9 L 12 9 L 10 7 Z";
                                            if (deskDelegate.modelData.kind === "app")
                                                return "M 5 5 L 19 5 L 19 19 L 5 19 Z M 9 9 L 15 12 L 9 15 Z";
                                            return "M 6 3 L 14 3 L 18 7 L 18 21 L 6 21 Z M 14 3 L 14 7 L 18 7";
                                        }
                                    }
                                }

                                Text {
                                    width: parent.width
                                    horizontalAlignment: Text.AlignHCenter
                                    maximumLineCount: 2
                                    wrapMode: Text.Wrap
                                    elide: Text.ElideRight
                                    text: deskDelegate.modelData.label
                                    color: "#FFFFFF"
                                    font.family: "Inter"
                                    font.pixelSize: 11
                                    font.weight: Font.Medium
                                    style: Text.Raised
                                    styleColor: "#AA000000"
                                }
                            }

                            MouseArea {
                                id: deskMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.selectedDesktopPath = deskDelegate.modelData.path
                                onDoubleClicked: root.openDesktopEntry(deskDelegate.modelData)
                            }
                        }
                    }
                }
            }

            // Floating Bottom App Icon Dock (no outer screen border)
            PanelWindow {
                id: bottomDockWindow
                visible: screenScope.isPrimary && root.dockItems.length > 0
                screen: screenScope.modelData
                color: "transparent"
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
                exclusionMode: ExclusionMode.Ignore
                margins.bottom: 10
                anchors { bottom: true }
                implicitWidth: bottomActionDock.width + 16
                implicitHeight: root.dockIconSize + 36

                Item {
                    id: bottomActionDock
                    anchors.bottom: parent.bottom
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: dockIconsRow.implicitWidth + 24
                    height: root.dockIconSize + 20

                    Behavior on height { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                    // Scroll wheel anywhere on the dock resizes app icons smoothly (30px - 56px)
                    WheelHandler {
                        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                        onWheel: event => {
                            const step = event.angleDelta.y > 0 ? 3 : -3;
                            root.dockIconSize = Math.max(30, Math.min(56, root.dockIconSize + step));
                        }
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: 22
                        color: root.themeSurface
                        border.width: 1
                        border.color: root.themeSurfaceBorder
                        antialiasing: true

                        Row {
                            id: dockIconsRow
                            anchors.centerIn: parent
                            spacing: 8

                            Repeater {
                                model: root.dockItems

                                delegate: Item {
                                    id: appDelegate
                                    required property var modelData
                                    readonly property bool isRunning: Boolean(modelData.toplevel)
                                    readonly property bool isActive: Boolean(modelData.toplevel && modelData.toplevel.activated)
                                    readonly property bool isMinimized: Boolean(modelData.toplevel && modelData.toplevel.minimized)
                                    width: root.dockIconSize + 10
                                    height: root.dockIconSize + 12

                                    function syncMinimizeRect() {
                                        if (modelData.toplevel && bottomDockWindow.visible && bottomDockWindow.contentItem && width > 0 && height > 0) {
                                            const pt = appDelegate.mapToItem(bottomDockWindow.contentItem, 0, 0);
                                            modelData.toplevel.setRectangle(
                                                bottomDockWindow,
                                                Qt.rect(Math.round(pt.x), Math.round(pt.y), Math.round(width), Math.round(height))
                                            );
                                        }
                                    }

                                    Component.onCompleted: Qt.callLater(syncMinimizeRect)
                                    onXChanged: Qt.callLater(syncMinimizeRect)
                                    onYChanged: Qt.callLater(syncMinimizeRect)
                                    onWidthChanged: Qt.callLater(syncMinimizeRect)
                                    onHeightChanged: Qt.callLater(syncMinimizeRect)
                                    onIsRunningChanged: Qt.callLater(syncMinimizeRect)

                                    // Hover tooltip above icon
                                    Rectangle {
                                        visible: appMouse.containsMouse
                                        anchors.bottom: parent.top
                                        anchors.bottomMargin: 8
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        width: Math.min(180, tooltipText.implicitWidth + 16)
                                        height: 24
                                        radius: 8
                                        color: root.themeSurface
                                        border.width: 1
                                        border.color: root.themeSurfaceBorder
                                        z: 20

                                        Text {
                                            id: tooltipText
                                            anchors.centerIn: parent
                                            width: Math.min(164, implicitWidth)
                                            elide: Text.ElideRight
                                            text: appDelegate.modelData.title
                                            font.family: "Inter"
                                            font.pixelSize: 11
                                            font.weight: Font.Medium
                                            color: root.themeTextPrimary
                                        }
                                    }

                                    onIsMinimizedChanged: {
                                        if (isRunning) {
                                            if (isMinimized)
                                                genieAbsorbAnim.restart();
                                            else
                                                genieRestoreAnim.restart();
                                        }
                                    }

                                    SequentialAnimation {
                                        id: genieAbsorbAnim
                                        ParallelAnimation {
                                            NumberAnimation { target: iconTile; property: "lampY"; to: 5; duration: 140; easing.type: Easing.InCubic }
                                            NumberAnimation { target: iconTile; property: "lampScale"; to: 0.82; duration: 140; easing.type: Easing.InCubic }
                                        }
                                        ParallelAnimation {
                                            NumberAnimation { target: iconTile; property: "lampY"; to: 0; duration: 240; easing.type: Easing.OutBack; easing.overshoot: 1.4 }
                                            NumberAnimation { target: iconTile; property: "lampScale"; to: 1.0; duration: 240; easing.type: Easing.OutBack; easing.overshoot: 1.4 }
                                        }
                                    }

                                    SequentialAnimation {
                                        id: genieRestoreAnim
                                        ParallelAnimation {
                                            NumberAnimation { target: iconTile; property: "lampY"; to: -8; duration: 150; easing.type: Easing.OutCubic }
                                            NumberAnimation { target: iconTile; property: "lampScale"; to: 1.14; duration: 150; easing.type: Easing.OutCubic }
                                        }
                                        ParallelAnimation {
                                            NumberAnimation { target: iconTile; property: "lampY"; to: 0; duration: 220; easing.type: Easing.OutBounce }
                                            NumberAnimation { target: iconTile; property: "lampScale"; to: 1.0; duration: 220; easing.type: Easing.OutCubic }
                                        }
                                    }

                                    Rectangle {
                                        id: iconTile
                                        property real lampY: 0
                                        property real lampScale: 1.0
                                        width: root.dockIconSize + 6
                                        height: root.dockIconSize + 6
                                        anchors.top: parent.top
                                        anchors.topMargin: lampY
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        radius: Math.round((root.dockIconSize + 6) * 0.30)
                                        scale: (appMouse.pressed ? 0.90 : (appMouse.containsMouse ? 1.12 : 1.0)) * lampScale
                                        color: appDelegate.isActive
                                            ? root.themePillHover
                                            : (appMouse.containsMouse ? root.themePillHover : root.themePillBg)
                                        opacity: appDelegate.isMinimized ? 0.62 : 1.0

                                        Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutBack } }
                                        Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                                        Behavior on color { ColorAnimation { duration: 140 } }

                                        Image {
                                            id: realAppIcon
                                            anchors.centerIn: parent
                                            width: root.dockIconSize - 6
                                            height: root.dockIconSize - 6
                                            source: appDelegate.modelData.iconPath ? ("file://" + appDelegate.modelData.iconPath) : ""
                                            fillMode: Image.PreserveAspectFit
                                            smooth: true
                                            mipmap: true
                                            visible: status === Image.Ready
                                        }

                                        VectorIcon {
                                            anchors.centerIn: parent
                                            visible: realAppIcon.status !== Image.Ready
                                            iconSize: Math.round((root.dockIconSize - 8) * 0.72)
                                            svgPath: root.fallbackSvgForApp(appDelegate.modelData.appClass, appDelegate.modelData.title)
                                            strokeColor: root.themeTextPrimary
                                        }
                                    }

                                    // Running / Active / Minimized indicator dot below icon
                                    Rectangle {
                                        visible: appDelegate.isRunning
                                        anchors.bottom: parent.bottom
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        width: appDelegate.isActive ? 14 : 5
                                        height: 4
                                        radius: 2
                                        color: appDelegate.isActive
                                            ? root.themeAccent
                                            : (appDelegate.isMinimized ? root.themeTextMuted : root.themeTextPrimary)
                                        opacity: appDelegate.isMinimized ? 0.55 : 0.9

                                        Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                                    }

                                    MouseArea {
                                        id: appMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.handleDockClick(appDelegate.modelData)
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
