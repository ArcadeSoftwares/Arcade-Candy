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
    readonly property color themePillBg: isDarkTheme ? "#1C212C" : "#F3F4F6"
    readonly property color themePillHover: isDarkTheme ? "#282F3E" : "#E5E7EB"
    readonly property color themeTextPrimary: isDarkTheme ? "#F8FAFC" : "#111827"
    readonly property color themeTextMuted: isDarkTheme ? "#9CA3AF" : "#4B5563"
    readonly property color themeAccent: "#00B8D4"

    // Resizable dock icon size (scroll wheel over dock adjusts between 30 and 56 px)
    property int dockIconSize: 38

    // Active workspace & window state polled from Hyprland
    property string activeAddress: ""
    property int activeWorkspaceId: 1
    property var dockItems: []
    property var pinnedApps: []
    property var iconCache: ({})
    property var seenWindowAddresses: ({})
    property bool initialPollDone: false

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

    // Discover installed pinned apps and resolve icon paths from .desktop files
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
                root.rebuildDockItems([]);
            }
        }
        Component.onCompleted: running = true
    }

    // Poll Hyprland active workspace, active window, and all client windows
    Process {
        id: windowPollProc
        command: ["sh", "-c", "hyprctl -j activeworkspace 2>/dev/null; echo '---SEP---'; hyprctl -j activewindow 2>/dev/null; echo '---SEP---'; hyprctl -j clients 2>/dev/null"]
        stdout: StdioCollector {
            onStreamFinished: {
                const parts = text.split("---SEP---");
                if (parts.length < 3)
                    return;

                try {
                    const ws = JSON.parse(parts[0].trim() || "{}");
                    if (ws && typeof ws.id === "number")
                        root.activeWorkspaceId = ws.id;
                } catch (e) {}

                try {
                    const win = JSON.parse(parts[1].trim() || "{}");
                    root.activeAddress = win.address || "";
                } catch (e) {
                    root.activeAddress = "";
                }

                try {
                    const clients = JSON.parse(parts[2].trim() || "[]");
                    // Auto-float newly opened normal windows so they behave like KDE/GNOME windows
                    const toFloat = [];
                    const nextSeen = Object.assign({}, root.seenWindowAddresses);
                    for (let i = 0; i < clients.length; i++) {
                        const c = clients[i];
                        if (!c || !c.address) continue;
                        if (!nextSeen[c.address]) {
                            nextSeen[c.address] = true;
                            if (root.initialPollDone && !c.floating) {
                                toFloat.push(c.address);
                            }
                        }
                    }
                    root.seenWindowAddresses = nextSeen;
                    root.initialPollDone = true;

                    if (toFloat.length > 0) {
                        const cmds = [];
                        for (let j = 0; j < toFloat.length; j++) {
                            cmds.push("hyprctl dispatch setfloating address:" + toFloat[j]);
                        }
                        root.runHypr(cmds.join(" && "));
                    }

                    root.rebuildDockItems(clients);
                } catch (e) {}
            }
        }
    }

    Timer {
        running: true
        repeat: true
        triggeredOnStart: true
        interval: 350
        onTriggered: {
            if (!windowPollProc.running)
                windowPollProc.running = true;
        }
    }

    Process {
        id: hyprDispatchProc
    }

    function runHypr(cmd) {
        hyprDispatchProc.command = ["sh", "-c", cmd];
        hyprDispatchProc.running = true;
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

    function rebuildDockItems(clients) {
        const items = [];
        const matchedClientAddrs = {};

        // 1. Pinned apps (attach running/minimized state if open)
        for (let i = 0; i < root.pinnedApps.length; i++) {
            const p = root.pinnedApps[i];
            let matched = null;
            for (let j = 0; j < clients.length; j++) {
                const c = clients[j];
                if (!c || !c.address) continue;
                const cClass = (c["class"] || "").toLowerCase();
                const pClass = p.appClass.toLowerCase();
                const pBin = p.execCmd.toLowerCase();
                if (cClass === pClass || cClass.indexOf(pBin) !== -1 || pClass.indexOf(cClass) !== -1 && cClass.length > 2) {
                    matched = c;
                    matchedClientAddrs[c.address] = true;
                    break;
                }
            }
            items.push({
                address: matched ? matched.address : "",
                appClass: matched ? (matched["class"] || p.appClass) : p.appClass,
                title: matched ? (matched.title || p.title) : p.title,
                execCmd: p.execCmd,
                iconPath: p.iconPath,
                isRunning: Boolean(matched),
                isMinimized: Boolean(matched && matched.workspace && matched.workspace.name === "special:minimized"),
                isActive: Boolean(matched && matched.address === root.activeAddress)
            });
        }

        // 2. Any other running or minimized windows not in pinnedApps
        for (let j = 0; j < clients.length; j++) {
            const c = clients[j];
            if (!c || !c.address || matchedClientAddrs[c.address]) continue;
            const cClass = c["class"] || "Window";
            items.push({
                address: c.address,
                appClass: cClass,
                title: c.title || cClass,
                execCmd: "",
                iconPath: "",
                isRunning: true,
                isMinimized: Boolean(c.workspace && c.workspace.name === "special:minimized"),
                isActive: (c.address === root.activeAddress)
            });
        }

        root.dockItems = items;
    }

    function handleDockClick(item) {
        if (!item) return;
        if (!item.isRunning) {
            if (item.execCmd)
                runHypr("nohup " + item.execCmd + " >/dev/null 2>&1 &");
            return;
        }
        if (item.isMinimized) {
            const ws = root.activeWorkspaceId > 0 ? root.activeWorkspaceId : 1;
            runHypr("hyprctl dispatch movetoworkspacesilent " + ws + ",address:" + item.address + " && hyprctl dispatch focuswindow address:" + item.address);
        } else if (item.isActive) {
            runHypr("hyprctl dispatch movetoworkspacesilent special:minimized,address:" + item.address);
        } else {
            runHypr("hyprctl dispatch focuswindow address:" + item.address);
        }
    }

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
            layer.enabled: true
            layer.samples: 4
            ShapePath {
                strokeColor: "transparent"
                fillColor: filletRoot.filletColor
                PathSvg { path: "M 0 0 L 16 0 A 16 16 0 0 0 0 16 Z" }
            }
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

            // 8px Top Border
            PanelWindow {
                screen: screenScope.modelData
                color: root.themeSurface
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
                exclusionMode: ExclusionMode.Auto
                exclusiveZone: 8
                implicitHeight: 8
                anchors { top: true; left: true; right: true }
            }

            // 8px Bottom Border
            PanelWindow {
                screen: screenScope.modelData
                color: root.themeSurface
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
                exclusionMode: ExclusionMode.Auto
                exclusiveZone: 8
                implicitHeight: 8
                anchors { bottom: true; left: true; right: true }
            }

            // 8px Left Border
            PanelWindow {
                screen: screenScope.modelData
                color: root.themeSurface
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
                exclusionMode: ExclusionMode.Auto
                exclusiveZone: 8
                implicitWidth: 8
                anchors { top: true; bottom: true; left: true }
            }

            // 8px Right Border
            PanelWindow {
                screen: screenScope.modelData
                color: root.themeSurface
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
                exclusionMode: ExclusionMode.Auto
                exclusiveZone: 8
                implicitWidth: 8
                anchors { top: true; bottom: true; right: true }
            }

            // 4 Curved Inner Corner Fillets (click-through)
            PanelWindow {
                screen: screenScope.modelData
                color: "transparent"
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
                exclusionMode: ExclusionMode.Ignore
                implicitWidth: 18
                implicitHeight: 18
                margins { top: 8; left: 8 }
                anchors { top: true; left: true }
                mask: Region {}
                CornerFillet { anchors.fill: parent; filletSize: 18; rotation: 0 }
            }

            PanelWindow {
                screen: screenScope.modelData
                color: "transparent"
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
                exclusionMode: ExclusionMode.Ignore
                implicitWidth: 18
                implicitHeight: 18
                margins { top: 8; right: 8 }
                anchors { top: true; right: true }
                mask: Region {}
                CornerFillet { anchors.fill: parent; filletSize: 18; rotation: 90 }
            }

            PanelWindow {
                screen: screenScope.modelData
                color: "transparent"
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
                exclusionMode: ExclusionMode.Ignore
                implicitWidth: 18
                implicitHeight: 18
                margins { bottom: 8; right: 8 }
                anchors { bottom: true; right: true }
                mask: Region {}
                CornerFillet { anchors.fill: parent; filletSize: 18; rotation: 180 }
            }

            PanelWindow {
                screen: screenScope.modelData
                color: "transparent"
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
                exclusionMode: ExclusionMode.Ignore
                implicitWidth: 18
                implicitHeight: 18
                margins { bottom: 8; left: 8 }
                anchors { bottom: true; left: true }
                mask: Region {}
                CornerFillet { anchors.fill: parent; filletSize: 18; rotation: 270 }
            }

            // Bottom-edge attached App Icon Dock (matching lockscreen S-curve dock)
            PanelWindow {
                id: bottomDockWindow
                visible: screenScope.isPrimary && root.dockItems.length > 0
                screen: screenScope.modelData
                color: "transparent"
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
                exclusionMode: ExclusionMode.Ignore
                margins.bottom: 8
                anchors { bottom: true }
                implicitWidth: bottomActionDock.width + 40
                implicitHeight: root.dockIconSize + 44

                Item {
                    id: bottomActionDock
                    anchors.bottom: parent.bottom
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: dockIconsRow.implicitWidth + 24
                    height: root.dockIconSize + 20
                    clip: false

                    Behavior on height { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                    // Scroll wheel anywhere on the dock resizes app icons smoothly (30px - 56px)
                    WheelHandler {
                        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                        onWheel: event => {
                            const step = event.angleDelta.y > 0 ? 3 : -3;
                            root.dockIconSize = Math.max(30, Math.min(56, root.dockIconSize + step));
                        }
                    }

                    // Left & right concave S-curves blending dock smoothly into bottom 8px border
                    CornerFillet {
                        anchors.right: parent.left
                        anchors.bottom: parent.bottom
                        filletSize: 16
                        rotation: 180
                    }

                    CornerFillet {
                        anchors.left: parent.right
                        anchors.bottom: parent.bottom
                        filletSize: 16
                        rotation: 270
                    }

                    Rectangle {
                        anchors.fill: parent
                        topLeftRadius: 22
                        topRightRadius: 22
                        bottomLeftRadius: 0
                        bottomRightRadius: 0
                        color: root.themeSurface

                        Row {
                            id: dockIconsRow
                            anchors.centerIn: parent
                            spacing: 8

                            Repeater {
                                model: root.dockItems

                                delegate: Item {
                                    id: appDelegate
                                    required property var modelData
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
                                        color: appDelegate.modelData.isActive
                                            ? root.themePillHover
                                            : (appMouse.containsMouse ? root.themePillHover : root.themePillBg)
                                        opacity: appDelegate.modelData.isMinimized ? 0.62 : 1.0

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
                                        visible: appDelegate.modelData.isRunning
                                        anchors.bottom: parent.bottom
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        width: appDelegate.modelData.isActive ? 14 : 5
                                        height: 4
                                        radius: 2
                                        color: appDelegate.modelData.isActive
                                            ? root.themeAccent
                                            : (appDelegate.modelData.isMinimized ? root.themeTextMuted : root.themeTextPrimary)
                                        opacity: appDelegate.modelData.isMinimized ? 0.55 : 0.9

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
