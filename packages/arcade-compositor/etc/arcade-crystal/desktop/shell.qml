import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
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
                const pClass = p.appClass.toLowerCase();
                const pBin = p.execCmd.toLowerCase();
                if (appId === pClass || appId.indexOf(pBin) !== -1 || (appId.length > 2 && pClass.indexOf(appId) !== -1)) {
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

                                    Rectangle {
                                        id: iconTile
                                        width: root.dockIconSize + 6
                                        height: root.dockIconSize + 6
                                        anchors.top: parent.top
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        radius: Math.round((root.dockIconSize + 6) * 0.30)
                                        scale: appMouse.pressed ? 0.90 : (appMouse.containsMouse ? 1.12 : 1.0)
                                        color: appDelegate.isActive
                                            ? root.themePillHover
                                            : (appMouse.containsMouse ? root.themePillHover : root.themePillBg)
                                        opacity: appDelegate.isMinimized ? 0.62 : 1.0

                                        Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutBack } }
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
