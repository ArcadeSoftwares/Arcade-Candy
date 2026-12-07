import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../components"

// 9. Dock Context Menu (Pin/Unpin, Move Left/Right, Quit)
Scope {
    required property var shellRoot
    required property var targetScreen
    required property bool isPrimary

    PanelWindow {
        visible: isPrimary && shellRoot.dockMenuOpen && Boolean(shellRoot.dockMenuItem)
        screen: targetScreen
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore
        margins.bottom: shellRoot.dockIconSize + 48
        margins.left: shellRoot.dockMenuX >= 0
            ? Math.max(12, Math.min(targetScreen.width - implicitWidth - 12, Math.round(shellRoot.dockMenuX - implicitWidth / 2)))
            : Math.round((targetScreen.width - implicitWidth) / 2)
        anchors { bottom: true; left: true }
        implicitWidth: 220
        implicitHeight: dockCtxCol.implicitHeight + 16

        Rectangle {
            anchors.fill: parent
            radius: 20
            color: shellRoot.themeSurface
            border.width: 1
            border.color: shellRoot.themeRim
            antialiasing: true
            scale: shellRoot.dockMenuOpen ? 1.0 : 0.92
            opacity: shellRoot.dockMenuOpen ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: 240; easing.type: Easing.OutQuint } }

            Column {
                id: dockCtxCol
                anchors.fill: parent
                anchors.margins: 8
                spacing: 3

                Text {
                    width: parent.width
                    leftPadding: 10
                    rightPadding: 10
                    topPadding: 4
                    bottomPadding: 5
                    elide: Text.ElideRight
                    text: shellRoot.dockMenuItem ? shellRoot.dockMenuItem.title : ""
                    color: shellRoot.themeTextMuted
                    font.family: shellRoot.uiFont
                    font.pixelSize: 11
                    font.weight: Font.SemiBold
                }

                Rectangle {
                    width: parent.width
                    height: 1
                    color: shellRoot.themeRim
                }

                Repeater {
                    model: {
                        const it = shellRoot.dockMenuItem;
                        if (!it) return [];
                        const list = [];
                        list.push({ label: it.toplevel ? "Show Window" : "Open", action: "open", svg: "M5 12 L19 12 M13 6 L19 12 L13 18" });
                        if (it.isPinned) {
                            if (it.pinnedIndex > 0)
                                list.push({ label: "Move Left", action: "left", svg: "M15 18 L9 12 L15 6" });
                            if (it.pinnedIndex >= 0 && it.pinnedIndex < shellRoot.pinnedApps.length - 1)
                                list.push({ label: "Move Right", action: "right", svg: "M9 18 L15 12 L9 6" });
                            list.push({ label: "Remove from Dock", action: "pin", svg: "M18 6 L6 18 M6 6 L18 18" });
                        } else {
                            list.push({ label: "Keep in Dock", action: "pin", svg: "M12 5 L12 19 M5 12 L19 12" });
                        }
                        if (it.toplevel) {
                            list.push({ label: "Quit", action: "quit", danger: true, svg: "M18.36 6.64 A9 9 0 1 1 5.64 6.64 M12 2 L12 12" });
                            list.push({ label: "Force Quit", action: "forcequit", danger: true, svg: "M18 6 L6 18 M6 6 L18 18" });
                        }
                        return list;
                    }

                    delegate: Rectangle {
                        required property var modelData
                        width: dockCtxCol.width
                        height: 34
                        radius: 11
                        color: ctxRowMouse.containsMouse ? (modelData.danger ? "#28FB7185" : shellRoot.themeAccentSoft) : "transparent"
                        Behavior on color { ColorAnimation { duration: 100 } }

                        Row {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.leftMargin: 11
                            spacing: 10

                            VectorIcon {
                                anchors.verticalCenter: parent.verticalCenter
                                iconSize: 15
                                strokeColor: modelData.danger ? "#FB7185" : shellRoot.themeTextPrimary
                                svgPath: modelData.svg
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: modelData.label
                                color: modelData.danger ? "#FB7185" : shellRoot.themeTextPrimary
                                font.family: shellRoot.uiFont
                                font.pixelSize: 13
                                font.weight: Font.Medium
                            }
                        }

                        MouseArea {
                            id: ctxRowMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                const act = modelData.action;
                                const item = shellRoot.dockMenuItem;
                                shellRoot.dockMenuOpen = false;
                                if (act === "open") shellRoot.handleDockClick(item);
                                else if (act === "left") shellRoot.movePinnedApp(item.pinnedIndex, -1);
                                else if (act === "right") shellRoot.movePinnedApp(item.pinnedIndex, 1);
                                else if (act === "pin") shellRoot.togglePinDockItem(item);
                                else if (act === "quit" && item && item.toplevel) item.toplevel.close();
                                else if (act === "forcequit" && item && item.toplevel) {
                                    item.toplevel.close();
                                    const cls = (item.appClass || "").replace(/[^a-zA-Z0-9._-]/g, "");
                                    if (cls.length > 1 && cls.toLowerCase() !== "wayfire" && cls.toLowerCase() !== "quickshell") {
                                        Quickshell.execDetached(["sh", "-c", "pkill -KILL -i -x \"" + cls + "\" || pkill -KILL -i \"" + cls + "\""]);
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // 9b. Dock Settings Card (2x3 visual tile grid, right-click on Dock background)
    PanelWindow {
        visible: isPrimary && shellRoot.dockSettingsOpen
        screen: targetScreen
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore
        margins.bottom: shellRoot.dockIconSize + 48
        anchors { bottom: true }
        implicitWidth: 432
        implicitHeight: dockSetCol.implicitHeight + 32

        Rectangle {
            anchors.fill: parent
            radius: 24
            color: shellRoot.themeSurfaceSolid
            border.width: 1
            border.color: shellRoot.themeRim
            antialiasing: true
            scale: shellRoot.dockSettingsOpen ? 1.0 : 0.92
            opacity: shellRoot.dockSettingsOpen ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: 240; easing.type: Easing.OutQuint } }

            MouseArea {
                anchors.fill: parent
                onPressed: mouse => mouse.accepted = true
            }

            Column {
                id: dockSetCol
                anchors.fill: parent
                anchors.margins: 16
                spacing: 14

                Row {
                    width: parent.width

                    Text {
                        width: parent.width - 24
                        text: "Dock Settings"
                        color: shellRoot.themeTextPrimary
                        font.family: shellRoot.uiFont
                        font.pixelSize: 14
                        font.weight: Font.Bold
                    }

                    VectorIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        iconSize: 14
                        strokeColor: shellRoot.themeTextMuted
                        svgPath: "M18 6 L6 18 M6 6 L18 18"
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: shellRoot.dockSettingsOpen = false
                        }
                    }
                }

                // Visibility Modes (Always visible, Auto hide, Dodge windows, Windows go below)
                Column {
                    width: parent.width
                    spacing: 6

                    Text {
                        text: "VISIBILITY"
                        color: shellRoot.themeTextMuted
                        font.family: shellRoot.uiFont
                        font.pixelSize: 10
                        font.weight: Font.Bold
                        font.letterSpacing: 0.8
                    }

                    Grid {
                        width: parent.width
                        columns: 2
                        columnSpacing: 8
                        rowSpacing: 8

                        Repeater {
                            model: [
                                { id: "always", label: "Always visible" },
                                { id: "autohide", label: "Auto hide" },
                                { id: "dodge", label: "Dodge windows" },
                                { id: "below", label: "Windows go below" }
                            ]
                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool active: shellRoot.dockVisibility === modelData.id
                                width: (dockSetCol.width - 8) / 2
                                height: 34
                                radius: 11
                                color: active ? shellRoot.themeAccentSoft : (visM.containsMouse ? shellRoot.themePillHover : shellRoot.themePillBg)
                                border.width: 1
                                border.color: active ? shellRoot.themeAccent : shellRoot.themeRim
                                Behavior on color { ColorAnimation { duration: 110 } }

                                Row {
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.left: parent.left
                                    anchors.leftMargin: 10
                                    spacing: 8

                                    Rectangle {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 8
                                        height: 8
                                        radius: 4
                                        color: active ? shellRoot.themeAccent : "transparent"
                                        border.width: active ? 0 : 1.5
                                        border.color: shellRoot.themeTextMuted
                                    }

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: modelData.label
                                        color: active ? shellRoot.themeTextPrimary : shellRoot.themeTextMuted
                                        font.family: shellRoot.uiFont
                                        font.pixelSize: 11
                                        font.weight: active ? Font.SemiBold : Font.Medium
                                    }
                                }

                                MouseArea {
                                    id: visM
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: shellRoot.dockVisibility = modelData.id
                                }
                            }
                        }
                    }
                }

                // 2x3 Visual Settings Grid (Alignment, Width, Style, Opacity, Magnify, Reset)
                Grid {
                    width: parent.width
                    columns: 3
                    columnSpacing: 10
                    rowSpacing: 10

                    Repeater {
                        model: [
                            { title: "Alignment", val: shellRoot.dockAlign === "center" ? "Center" : (shellRoot.dockAlign === "left" ? "Left" : "Right"), key: "align", active: true },
                            { title: "Width", val: shellRoot.dockWidthMode === "fit" ? "Fit Content" : "Fill Width", key: "width", active: shellRoot.dockWidthMode === "fill" },
                            { title: "Style", val: shellRoot.dockFloating ? "Floating" : "Merged", key: "float", active: !shellRoot.dockFloating },
                            { title: "Opacity", val: shellRoot.dockTranslucent ? "Translucent" : "Solid", key: "opacity", active: shellRoot.dockTranslucent },
                            { title: "Magnify", val: shellRoot.dockMagnify ? "Dynamic" : "Standard", key: "magnify", active: shellRoot.dockMagnify },
                            { title: "Defaults", val: "Reset", key: "reset", active: false }
                        ]

                        delegate: Column {
                            required property var modelData
                            width: (dockSetCol.width - 20) / 3
                            spacing: 5

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: modelData.title
                                color: shellRoot.themeTextMuted
                                font.family: shellRoot.uiFont
                                font.pixelSize: 11
                                font.weight: Font.SemiBold
                            }

                            Rectangle {
                                width: parent.width
                                height: 50
                                radius: 12
                                color: modelData.active ? shellRoot.themeAccentSoft : (tileM.containsMouse ? shellRoot.themePillHover : shellRoot.themePillBg)
                                border.width: 1
                                border.color: modelData.active ? shellRoot.themeAccent : shellRoot.themeRim

                                // Mini visual preview bar inside tile
                                Rectangle {
                                    visible: modelData.key !== "reset"
                                    anchors.bottom: parent.bottom
                                    anchors.bottomMargin: modelData.key === "float" && shellRoot.dockFloating ? 8 : 3
                                    anchors.horizontalCenter: modelData.key === "align" && shellRoot.dockAlign !== "center" ? undefined : parent.horizontalCenter
                                    anchors.left: modelData.key === "align" && shellRoot.dockAlign === "left" ? parent.left : undefined
                                    anchors.right: modelData.key === "align" && shellRoot.dockAlign === "right" ? parent.right : undefined
                                    anchors.leftMargin: 8
                                    anchors.rightMargin: 8
                                    width: modelData.key === "width" && shellRoot.dockWidthMode === "fill" ? (parent.width - 16) : 52
                                    height: 10
                                    radius: 5
                                    color: modelData.active ? shellRoot.themeAccent : shellRoot.themeTextMuted
                                    opacity: modelData.key === "opacity" && shellRoot.dockTranslucent ? 0.65 : 1.0
                                }

                                Text {
                                    anchors.top: modelData.key === "reset" ? undefined : parent.top
                                    anchors.topMargin: 8
                                    anchors.centerIn: modelData.key === "reset" ? parent : undefined
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: modelData.val
                                    color: shellRoot.themeTextPrimary
                                    font.family: shellRoot.uiFont
                                    font.pixelSize: 11
                                    font.weight: Font.SemiBold
                                }

                                MouseArea {
                                    id: tileM
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        const k = modelData.key;
                                        if (k === "align") shellRoot.dockAlign = shellRoot.dockAlign === "center" ? "left" : (shellRoot.dockAlign === "left" ? "right" : "center");
                                        else if (k === "width") shellRoot.dockWidthMode = shellRoot.dockWidthMode === "fit" ? "fill" : "fit";
                                        else if (k === "opacity") shellRoot.dockTranslucent = !shellRoot.dockTranslucent;
                                        else if (k === "float") shellRoot.dockFloating = !shellRoot.dockFloating;
                                        else if (k === "magnify") shellRoot.dockMagnify = !shellRoot.dockMagnify;
                                        else if (k === "reset") {
                                            shellRoot.dockAlign = "center";
                                            shellRoot.dockWidthMode = "fit";
                                            shellRoot.dockVisibility = "dodge";
                                            shellRoot.dockTranslucent = true;
                                            shellRoot.dockFloating = false;
                                            shellRoot.dockMagnify = true;
                                            shellRoot.dockIconSize = 48;
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Icon Size (- 48 +)
                Row {
                    width: parent.width
                    spacing: 8

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 124
                        text: "Dock Icon Size"
                        color: shellRoot.themeTextPrimary
                        font.family: shellRoot.uiFont
                        font.pixelSize: 12
                        font.weight: Font.Medium
                    }

                    Rectangle {
                        width: 32; height: 28; radius: 9
                        color: decM.containsMouse ? shellRoot.themePillHover : shellRoot.themePillBg
                        Text { anchors.centerIn: parent; text: "−"; color: shellRoot.themeTextPrimary; font.pixelSize: 14; font.weight: Font.Bold }
                        MouseArea { id: decM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: shellRoot.dockIconSize = Math.max(36, shellRoot.dockIconSize - 4) }
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 32
                        horizontalAlignment: Text.AlignHCenter
                        text: shellRoot.dockIconSize
                        color: shellRoot.themeTextPrimary
                        font.family: shellRoot.uiFont
                        font.pixelSize: 12
                        font.weight: Font.SemiBold
                    }

                    Rectangle {
                        width: 32; height: 28; radius: 9
                        color: incM.containsMouse ? shellRoot.themePillHover : shellRoot.themePillBg
                        Text { anchors.centerIn: parent; text: "+"; color: shellRoot.themeTextPrimary; font.pixelSize: 14; font.weight: Font.Bold }
                        MouseArea { id: incM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: shellRoot.dockIconSize = Math.min(68, shellRoot.dockIconSize + 4) }
                    }
                }
            }
        }
    }

    // 9c. Hover Window-Preview Switcher (shows all open windows of hovered dock app)
    Timer {
        id: dockPreviewCloseTimer
        interval: 240
        onTriggered: shellRoot.dockPreviewOpen = false
    }

    PanelWindow {
        visible: isPrimary && shellRoot.dockPreviewOpen && Boolean(shellRoot.dockPreviewItem) && !shellRoot.dockMenuOpen && !shellRoot.dockSettingsOpen
        screen: targetScreen
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore
        margins.bottom: shellRoot.dockIconSize + 44
        anchors { bottom: true }
        implicitWidth: Math.min(820, Math.max(240, previewRow.implicitWidth + 24))
        implicitHeight: 112

        Rectangle {
            anchors.fill: parent
            radius: 18
            color: shellRoot.themeSurface
            border.width: 1
            border.color: shellRoot.themeRim
            antialiasing: true
            scale: shellRoot.dockPreviewOpen ? 1.0 : 0.94
            Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                onEntered: dockPreviewCloseTimer.stop()
                onExited: dockPreviewCloseTimer.restart()
            }

            Row {
                id: previewRow
                anchors.centerIn: parent
                spacing: 10

                Repeater {
                    model: (shellRoot.dockPreviewItem && shellRoot.dockPreviewItem.toplevels) ? shellRoot.dockPreviewItem.toplevels : []

                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool isAct: Boolean(modelData && modelData.activated)
                        width: 176
                        height: 86
                        radius: 13
                        color: prevCardM.containsMouse ? shellRoot.themeAccentSoft : (isAct ? shellRoot.themePillHover : shellRoot.themePillBg)
                        border.width: 1
                        border.color: isAct ? shellRoot.themeAccent : shellRoot.themeRim

                        Column {
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 6

                            Row {
                                width: parent.width
                                spacing: 8

                                Image {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 22
                                    height: 22
                                    source: (shellRoot.dockPreviewItem && shellRoot.dockPreviewItem.iconPath) ? ("file://" + shellRoot.themedIconPath(shellRoot.dockPreviewItem.iconPath)) : ""
                                    fillMode: Image.PreserveAspectFit
                                    smooth: true
                                    visible: status === Image.Ready
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width - 48
                                    elide: Text.ElideRight
                                    text: shellRoot.dockPreviewItem ? shellRoot.dockPreviewItem.title : ""
                                    color: shellRoot.themeTextMuted
                                    font.family: shellRoot.uiFont
                                    font.pixelSize: 10
                                    font.weight: Font.SemiBold
                                }

                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 18; height: 18; radius: 9
                                    color: prevCloseM.containsMouse ? "#44FB7185" : "transparent"
                                    VectorIcon {
                                        anchors.centerIn: parent
                                        iconSize: 10
                                        strokeColor: prevCloseM.containsMouse ? "#FB7185" : shellRoot.themeTextMuted
                                        svgPath: "M18 6 L6 18 M6 6 L18 18"
                                    }
                                    MouseArea {
                                        id: prevCloseM
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (modelData) modelData.close();
                                        }
                                    }
                                }
                            }

                            Text {
                                width: parent.width
                                elide: Text.ElideRight
                                maximumLineCount: 2
                                wrapMode: Text.WordWrap
                                text: modelData ? (modelData.title || "Window") : ""
                                color: shellRoot.themeTextPrimary
                                font.family: shellRoot.uiFont
                                font.pixelSize: 12
                                font.weight: Font.Medium
                            }
                        }

                        MouseArea {
                            id: prevCardM
                            anchors.fill: parent
                            z: -1
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: dockPreviewCloseTimer.stop()
                            onClicked: {
                                if (modelData) {
                                    modelData.minimized = false;
                                    modelData.activate();
                                }
                                shellRoot.dockPreviewOpen = false;
                            }
                        }
                    }
                }
            }
        }
    }

}
