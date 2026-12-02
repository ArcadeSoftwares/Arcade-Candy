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
    readonly property color themeRedBg: isDarkTheme ? "#3B181E" : "#FEE2E2"
    readonly property color themeRedHover: isDarkTheme ? "#561E27" : "#FECACA"
    readonly property color themeRedText: isDarkTheme ? "#FF8E9C" : "#DC2626"

    // Active & minimized window state polled from Hyprland
    property string activeAddress: ""
    property string activeTitle: ""
    property string activeClass: ""
    property bool activeFloating: false
    property bool activeMaximized: false
    property int activeWorkspaceId: 1
    property var minimizedWindows: []
    property bool dockExpanded: true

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

    // Poll active window, active workspace, and minimized windows from Hyprland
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
                    root.activeTitle = win.title || "";
                    root.activeClass = win["class"] || "";
                    root.activeFloating = Boolean(win.floating);
                    root.activeMaximized = (win.fullscreen === 1 || win.fullscreen === 2);
                } catch (e) {
                    root.activeAddress = "";
                    root.activeTitle = "";
                    root.activeClass = "";
                    root.activeFloating = false;
                    root.activeMaximized = false;
                }

                try {
                    const clients = JSON.parse(parts[2].trim() || "[]");
                    const mins = [];
                    for (let i = 0; i < clients.length; i++) {
                        const c = clients[i];
                        if (c && c.workspace && c.workspace.name === "special:minimized") {
                            mins.push({
                                address: c.address || "",
                                title: c.title || c["class"] || "Window",
                                appClass: c["class"] || ""
                            });
                        }
                    }
                    root.minimizedWindows = mins;
                } catch (e) {
                    root.minimizedWindows = [];
                }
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

    function minimizeActiveWindow() {
        if (!root.activeAddress)
            return;
        runHypr("hyprctl dispatch movetoworkspacesilent special:minimized,address:" + root.activeAddress);
    }

    function restoreWindow(address) {
        if (!address)
            return;
        const ws = root.activeWorkspaceId > 0 ? root.activeWorkspaceId : 1;
        runHypr("hyprctl dispatch movetoworkspacesilent " + ws + ",address:" + address + " && hyprctl dispatch focuswindow address:" + address);
    }

    function toggleMaximizeActiveWindow() {
        if (!root.activeAddress)
            return;
        runHypr("hyprctl dispatch fullscreen 1");
    }

    function toggleFloatResizeActiveWindow() {
        if (!root.activeAddress)
            return;
        if (root.activeFloating) {
            runHypr("hyprctl dispatch togglefloating address:" + root.activeAddress);
        } else {
            runHypr("hyprctl dispatch togglefloating address:" + root.activeAddress + " && hyprctl dispatch resizeactive exact 68% 72% && hyprctl dispatch centerwindow");
        }
    }

    function closeActiveWindow() {
        if (!root.activeAddress)
            return;
        runHypr("hyprctl dispatch closewindow address:" + root.activeAddress);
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
        property real iconSize: 15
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

            // Bottom-edge attached window control dock (matching lockscreen S-curve dock)
            PanelWindow {
                id: bottomDockWindow
                visible: screenScope.isPrimary && (root.activeAddress !== "" || root.minimizedWindows.length > 0)
                screen: screenScope.modelData
                color: "transparent"
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
                exclusionMode: ExclusionMode.Ignore
                margins.bottom: 8
                anchors { bottom: true }
                implicitWidth: bottomActionDock.width + 36
                implicitHeight: 58

                Item {
                    id: bottomActionDock
                    anchors.bottom: parent.bottom
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: bottomActionRow.implicitWidth + 28
                    height: (root.activeAddress !== "" || root.minimizedWindows.length > 0) ? 54 : 0
                    clip: false

                    Behavior on height { NumberAnimation { duration: 340; easing.type: Easing.OutBack; easing.overshoot: 0.65 } }

                    // Left & right concave S-curves blending dock smoothly into bottom 8px border
                    CornerFillet {
                        anchors.right: parent.left
                        anchors.bottom: parent.bottom
                        filletSize: 16 * Math.min(1, bottomActionDock.height / 36.0)
                        rotation: 180
                    }

                    CornerFillet {
                        anchors.left: parent.right
                        anchors.bottom: parent.bottom
                        filletSize: 16 * Math.min(1, bottomActionDock.height / 36.0)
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
                            id: bottomActionRow
                            anchors.centerIn: parent
                            spacing: 8

                            // Window control actions when a window is focused
                            Repeater {
                                model: root.activeAddress !== "" ? [
                                    {
                                        key: "min",
                                        label: "Minimize",
                                        icon: "M 5 18 L 19 18",
                                        isClose: false,
                                        isActive: false
                                    },
                                    {
                                        key: "max",
                                        label: root.activeMaximized ? "Restore" : "Maximize",
                                        icon: root.activeMaximized
                                            ? "M 8 8 L 19 8 L 19 19 L 8 19 Z M 5 15 L 5 5 L 15 5"
                                            : "M 5 5 L 19 5 L 19 19 L 5 19 Z",
                                        isClose: false,
                                        isActive: root.activeMaximized
                                    },
                                    {
                                        key: "float",
                                        label: root.activeFloating ? "Tile" : "Resize",
                                        icon: "M 15 3 L 21 3 L 21 9 M 9 21 L 3 21 L 3 15 M 21 3 L 14 10 M 3 21 L 10 14",
                                        isClose: false,
                                        isActive: root.activeFloating
                                    },
                                    {
                                        key: "close",
                                        label: "Close",
                                        icon: "M 6 6 L 18 18 M 18 6 L 6 18",
                                        isClose: true,
                                        isActive: false
                                    }
                                ] : []

                                delegate: Rectangle {
                                    required property var modelData
                                    width: actionInnerRow.implicitWidth + 24
                                    height: 36
                                    radius: 18
                                    color: modelData.isClose
                                        ? (actionMouse.containsMouse ? root.themeRedHover : root.themeRedBg)
                                        : (actionMouse.containsMouse || modelData.isActive ? root.themePillHover : root.themePillBg)

                                    Behavior on color { ColorAnimation { duration: 140 } }

                                    Row {
                                        id: actionInnerRow
                                        anchors.centerIn: parent
                                        spacing: 7

                                        VectorIcon {
                                            anchors.verticalCenter: parent.verticalCenter
                                            iconSize: 14
                                            svgPath: modelData.icon
                                            strokeColor: modelData.isClose ? root.themeRedText : root.themeTextPrimary
                                        }

                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: modelData.label
                                            font.family: "Inter"
                                            font.pixelSize: 12
                                            font.weight: Font.DemiBold
                                            color: modelData.isClose ? root.themeRedText : root.themeTextPrimary
                                        }
                                    }

                                    MouseArea {
                                        id: actionMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (modelData.key === "min")
                                                root.minimizeActiveWindow();
                                            else if (modelData.key === "max")
                                                root.toggleMaximizeActiveWindow();
                                            else if (modelData.key === "float")
                                                root.toggleFloatResizeActiveWindow();
                                            else if (modelData.key === "close")
                                                root.closeActiveWindow();
                                        }
                                    }
                                }
                            }

                            // Divider if both active controls and minimized windows exist
                            Rectangle {
                                visible: root.activeAddress !== "" && root.minimizedWindows.length > 0
                                width: 1
                                height: 22
                                anchors.verticalCenter: parent.verticalCenter
                                color: root.isDarkTheme ? "#2D3546" : "#D1D5DB"
                            }

                            // Minimized window restore pills
                            Repeater {
                                model: root.minimizedWindows

                                delegate: Rectangle {
                                    required property var modelData
                                    width: Math.min(180, minInnerRow.implicitWidth + 22)
                                    height: 36
                                    radius: 18
                                    clip: true
                                    color: minMouse.containsMouse ? root.themePillHover : root.themePillBg

                                    Behavior on color { ColorAnimation { duration: 140 } }

                                    Row {
                                        id: minInnerRow
                                        anchors.centerIn: parent
                                        spacing: 6

                                        VectorIcon {
                                            anchors.verticalCenter: parent.verticalCenter
                                            iconSize: 13
                                            svgPath: "M 4 12 L 12 4 L 20 12 M 12 4 L 12 20"
                                            strokeColor: root.themeTextMuted
                                        }

                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: Math.min(130, implicitWidth)
                                            elide: Text.ElideRight
                                            text: modelData.title || modelData.appClass || "Window"
                                            font.family: "Inter"
                                            font.pixelSize: 12
                                            font.weight: Font.Medium
                                            color: root.themeTextPrimary
                                        }
                                    }

                                    MouseArea {
                                        id: minMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.restoreWindow(modelData.address)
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
