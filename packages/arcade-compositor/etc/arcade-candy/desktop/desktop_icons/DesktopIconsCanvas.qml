import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../components"

// 6. Desktop Icons Canvas (~/Desktop — free drag placement, resizable, Delete key)
PanelWindow {
    required property var shellRoot
    required property var targetScreen
    required property bool isPrimary
    id: desktopPanel
    visible: isPrimary && (shellRoot.desktopEntries.length > 0 || shellRoot.desktopMenuOpen)
    screen: targetScreen
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.keyboardFocus: (shellRoot.selectedDesktopPath !== "" && !shellRoot.appMenuOpen && !shellRoot.spotlightOpen && !shellRoot.promptModalOpen && !shellRoot.confirmModalOpen && !shellRoot.errorModalOpen) ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }
    margins.top: 54
    margins.bottom: 96
    margins.left: 24
    margins.right: 24

    Item {
        id: desktopCanvas
        anchors.fill: parent
        focus: shellRoot.selectedDesktopPath !== ""
        readonly property var layoutMap: shellRoot.computeDesktopLayout(shellRoot.desktopEntries, shellRoot.desktopPositions, width, height, shellRoot.desktopIconSize, shellRoot.desktopArrange)

        Keys.onPressed: event => {
            if (event.key === Qt.Key_Delete || event.key === Qt.Key_Backspace) {
                const targets = (shellRoot.selectedDesktopPaths || []).filter(p => p && p !== "arcade://installer" && p !== "arcade://trash");
                if (targets.length === 0 && shellRoot.selectedDesktopPath && shellRoot.selectedDesktopPath !== "arcade://installer" && shellRoot.selectedDesktopPath !== "arcade://trash")
                    targets.push(shellRoot.selectedDesktopPath);
                if (targets.length > 0) {
                    shellRoot.confirmModalTargets = targets;
                    shellRoot.confirmModalTargetPath = targets[0];
                    if (targets.length === 1) {
                        const nm = targets[0].split("/").pop() || "item";
                        shellRoot.confirmModalTitle = "Move to Trash?";
                        shellRoot.confirmModalMessage = "Are you sure you want to move \"" + nm + "\" to the Trash?";
                    } else {
                        shellRoot.confirmModalTitle = "Move " + targets.length + " Items to Trash?";
                        shellRoot.confirmModalMessage = "Are you sure you want to move these " + targets.length + " selected items to the Trash?";
                    }
                    shellRoot.confirmModalOpen = true;
                    event.accepted = true;
                }
            }
        }

        MouseArea {
            id: desktopBgMouse
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            property real selStartX: 0
            property real selStartY: 0
            property bool selActive: false
            property real selX: 0
            property real selY: 0
            property real selW: 0
            property real selH: 0

            onPressed: mouse => {
                selStartX = mouse.x;
                selStartY = mouse.y;
                selActive = false;
                selX = mouse.x; selY = mouse.y; selW = 0; selH = 0;
                shellRoot.closeAllPopups();
            }

            onPositionChanged: mouse => {
                if (!(mouse.buttons & (Qt.LeftButton | Qt.RightButton))) return;
                if (!selActive && (Math.abs(mouse.x - selStartX) > 6 || Math.abs(mouse.y - selStartY) > 6))
                    selActive = true;
                if (!selActive) return;
                selX = Math.min(selStartX, mouse.x);
                selY = Math.min(selStartY, mouse.y);
                selW = Math.abs(mouse.x - selStartX);
                selH = Math.abs(mouse.y - selStartY);

                const hits = [];
                const cellW = shellRoot.desktopIconSize + 44;
                const cellH = shellRoot.desktopIconSize + 48;
                const lmap = desktopCanvas.layoutMap;
                for (let i = 0; i < shellRoot.desktopEntries.length; i++) {
                    const p = shellRoot.desktopEntries[i].path;
                    const pos = lmap[p];
                    if (!pos) continue;
                    if (pos.x < selX + selW && pos.x + cellW > selX && pos.y < selY + selH && pos.y + cellH > selY)
                        hits.push(p);
                }
                shellRoot.selectedDesktopPaths = hits;
                shellRoot.selectedDesktopPath = hits.length > 0 ? hits[0] : "";
                if (hits.length > 0) desktopCanvas.forceActiveFocus();
            }

            onReleased: mouse => {
                if (selActive) {
                    selActive = false;
                    selW = 0; selH = 0;
                    return;
                }
                shellRoot.selectedDesktopPath = "";
                shellRoot.selectedDesktopPaths = [];
                if (mouse.button === Qt.RightButton) {
                    shellRoot.desktopMenuEntry = null;
                    shellRoot.desktopMenuX = mouse.x;
                    shellRoot.desktopMenuY = mouse.y;
                    shellRoot.desktopMenuOpen = true;
                }
            }
        }

        // Translucent Marquee Selection Box
        Rectangle {
            visible: desktopBgMouse.selActive && desktopBgMouse.selW > 2 && desktopBgMouse.selH > 2
            x: desktopBgMouse.selX
            y: desktopBgMouse.selY
            width: desktopBgMouse.selW
            height: desktopBgMouse.selH
            radius: 6
            color: Qt.rgba(shellRoot.themeAccent.r, shellRoot.themeAccent.g, shellRoot.themeAccent.b, 0.18)
            border.width: 1
            border.color: shellRoot.themeAccent
            z: 25
        }

        Repeater {
            model: shellRoot.desktopEntries

            delegate: Rectangle {
                id: deskDelegate
                required property var modelData
                required property int index
                readonly property bool isSelected: shellRoot.selectedDesktopPath === modelData.path || (shellRoot.selectedDesktopPaths && shellRoot.selectedDesktopPaths.indexOf(modelData.path) !== -1)
                readonly property int cellW: Math.max(98, shellRoot.desktopIconSize + 52)
                readonly property int cellH: Math.max(102, shellRoot.desktopIconSize + 54)
                readonly property var slotPos: desktopCanvas.layoutMap[modelData.path]
                x: slotPos ? slotPos.x : 0
                y: slotPos ? slotPos.y : 0
                width: cellW
                height: cellH
                radius: 12
                color: isSelected ? shellRoot.themeAccentSoft : (dIconMouse.containsMouse ? shellRoot.themePillBg : "transparent")
                border.width: isSelected ? 1 : 0
                border.color: shellRoot.themeAccent
                z: dIconMouse.dragging ? 20 : 1

                Column {
                    anchors.centerIn: parent
                    spacing: 5

                    Item {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: shellRoot.desktopIconSize
                        height: shellRoot.desktopIconSize

                        // Show subtle tile only for generic files without an icon image (folders & app icons sit cleanly on desktop)
                        Rectangle {
                            anchors.fill: parent
                            radius: 12
                            visible: deskImg.status !== Image.Ready && modelData.kind !== "dir"
                            color: shellRoot.themeSurface
                            border.width: 1
                            border.color: shellRoot.themeRim
                        }

                        Image {
                            id: deskImg
                            anchors.fill: parent
                            source: modelData.iconPath ? ("file://" + shellRoot.themedIconPath(modelData.iconPath)) : ""
                            sourceSize.width: 128
                            sourceSize.height: 128
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                            visible: status === Image.Ready
                        }

                        VectorIcon {
                            anchors.centerIn: parent
                            visible: deskImg.status !== Image.Ready
                            iconSize: Math.round(shellRoot.desktopIconSize * 0.52)
                            strokeColor: modelData.kind === "dir" ? "#60A5FA" : (modelData.kind === "app" ? "#F59E0B" : shellRoot.themeTextPrimary)
                            svgPath: modelData.kind === "dir"
                                ? "M 3 7 L 3 19 L 21 19 L 21 9 L 12 9 L 10 7 Z"
                                : (modelData.kind === "app" ? "M 12 3 L 20 8 L 20 16 L 12 21 L 4 16 L 4 8 Z" : "M 6 3 L 14 3 L 19 8 L 19 21 L 6 21 Z M 14 3 L 14 8 L 19 8")
                        }
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: deskDelegate.width - 8
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                        maximumLineCount: 2
                        wrapMode: Text.WordWrap
                        text: modelData.label
                        color: "#FFFFFF"
                        font.family: shellRoot.uiFont
                        font.pixelSize: 11
                        font.weight: Font.Medium
                        style: Text.Raised
                        styleColor: "#90000000"
                    }
                }

                MouseArea {
                    id: dIconMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: dragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                    property real startX: 0
                    property real startY: 0
                    property real origX: 0
                    property real origY: 0
                    property bool dragging: false
                    onPressed: mouse => {
                        if (mouse.button === Qt.LeftButton) {
                            startX = mouse.x;
                            startY = mouse.y;
                            origX = deskDelegate.x;
                            origY = deskDelegate.y;
                            dragging = false;
                        }
                    }
                    onPositionChanged: mouse => {
                        if (!(mouse.buttons & Qt.LeftButton)) return;
                        if (!dragging && (Math.abs(mouse.x - startX) > 6 || Math.abs(mouse.y - startY) > 6))
                            dragging = true;
                        if (!dragging) return;
                        const pt = dIconMouse.mapToItem(desktopCanvas, mouse.x, mouse.y);
                        const nx = Math.max(0, Math.min(desktopCanvas.width - deskDelegate.width, pt.x - startX));
                        const ny = Math.max(0, Math.min(desktopCanvas.height - deskDelegate.height, pt.y - startY));
                        deskDelegate.x = nx;
                        deskDelegate.y = ny;
                    }
                    onReleased: mouse => {
                        if (dragging) {
                            dragging = false;
                            const trashPos = desktopCanvas.layoutMap["arcade://trash"];
                            if (modelData.path !== "arcade://trash" && modelData.path !== "arcade://installer" && trashPos) {
                                const cx = deskDelegate.x + deskDelegate.width * 0.5;
                                const cy = deskDelegate.y + deskDelegate.height * 0.5;
                                if (cx >= trashPos.x - 10 && cx <= trashPos.x + deskDelegate.width + 10 &&
                                    cy >= trashPos.y - 10 && cy <= trashPos.y + deskDelegate.height + 10) {
                                    deskDelegate.x = origX;
                                    deskDelegate.y = origY;
                                    const sel = (shellRoot.selectedDesktopPaths || []).filter(p => p && p !== "arcade://installer" && p !== "arcade://trash");
                                    const targets = (sel.length > 1 && sel.indexOf(modelData.path) !== -1) ? sel : [modelData.path];
                                    shellRoot.confirmModalTargets = targets;
                                    shellRoot.confirmModalTargetPath = targets[0];
                                    if (targets.length === 1) {
                                        shellRoot.confirmModalTitle = "Move to Trash?";
                                        shellRoot.confirmModalMessage = "Are you sure you want to move \"" + modelData.label + "\" to the Trash?";
                                    } else {
                                        shellRoot.confirmModalTitle = "Move " + targets.length + " Items to Trash?";
                                        shellRoot.confirmModalMessage = "Are you sure you want to move these " + targets.length + " selected items to the Trash?";
                                    }
                                    shellRoot.confirmModalOpen = true;
                                    return;
                                }
                            }
                            const next = Object.assign({}, shellRoot.desktopPositions || {});
                            next[modelData.path] = { x: Math.round(deskDelegate.x), y: Math.round(deskDelegate.y) };
                            shellRoot.desktopPositions = next;
                            shellRoot.saveDesktopPositions();
                        }
                    }
                    onClicked: mouse => {
                        if (shellRoot.selectedDesktopPaths.indexOf(modelData.path) === -1) {
                            shellRoot.selectedDesktopPaths = [modelData.path];
                        }
                        shellRoot.selectedDesktopPath = modelData.path;
                        desktopCanvas.forceActiveFocus();
                        if (mouse.button === Qt.RightButton) {
                            shellRoot.closeAllPopups();
                            const pt = dIconMouse.mapToItem(desktopCanvas, mouse.x, mouse.y);
                            shellRoot.desktopMenuEntry = modelData;
                            shellRoot.desktopMenuX = pt.x;
                            shellRoot.desktopMenuY = pt.y;
                            shellRoot.folderPreviewOpen = false;
                            shellRoot.desktopMenuOpen = true;
                        } else {
                            shellRoot.desktopMenuOpen = false;
                        }
                    }
                    onDoubleClicked: mouse => {
                        if (mouse.button === Qt.LeftButton)
                            shellRoot.openDesktopEntry(modelData);
                    }
                }

                // KDE-style Folder Preview Toggle Badge (▲) on top-left of folder icon
                Rectangle {
                    visible: modelData.kind === "dir" && shellRoot.desktopShowPreviews && (dIconMouse.containsMouse || fPrevBadgeM.containsMouse || deskDelegate.isSelected)
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.topMargin: 2
                    anchors.leftMargin: 4
                    width: 20
                    height: 20
                    radius: 10
                    color: fPrevBadgeM.containsMouse ? shellRoot.themeAccent : "#BB18181B"
                    border.width: 1
                    border.color: "#44FFFFFF"
                    z: 15

                    VectorIcon {
                        anchors.centerIn: parent
                        iconSize: 10
                        strokeColor: "#FFFFFF"
                        svgPath: "M6 14 L12 8 L18 14"
                    }

                    MouseArea {
                        id: fPrevBadgeM
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            shellRoot.openFolderPreview(modelData.path, modelData.label, deskDelegate.x + deskDelegate.width + 6, deskDelegate.y);
                        }
                    }
                }
            }
        }

        // Desktop Right-Click Context Menu (iOS Liquid Glass style)
        Rectangle {
            id: desktopCtxMenu
            visible: opacity > 0.01
            opacity: shellRoot.desktopMenuOpen ? 1 : 0
            x: Math.max(8, Math.min(desktopCanvas.width - width - 8, shellRoot.desktopMenuX))
            y: Math.max(8, Math.min(desktopCanvas.height - height - 8, shellRoot.desktopMenuY))
            width: 236
            height: dCtxCol.implicitHeight + 16
            radius: 20
            color: shellRoot.themeSurface
            border.width: 1
            border.color: shellRoot.themeRim
            antialiasing: true
            z: 30
            scale: shellRoot.desktopMenuOpen ? 1.0 : 0.92
            Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }

            MouseArea {
                anchors.fill: parent
                onPressed: mouse => mouse.accepted = true
            }

            Column {
                id: dCtxCol
                anchors.fill: parent
                anchors.margins: 8
                spacing: 3

                Repeater {
                    model: {
                        const e = shellRoot.desktopMenuEntry;
                        if (e) {
                            const list = [{ label: "Open", action: "open", svg: "M5 12 L19 12 M13 6 L19 12 L13 18" }];
                            if (e.path === "arcade://trash") {
                                list.push({ label: "Empty Trash", action: "empty_trash", danger: true, svg: "M3 6 L21 6 M8 6 L8 4 L16 4 L16 6 M19 6 L18 20 L6 20 L5 6" });
                            } else if (e.path !== "arcade://installer") {
                                if (e.kind === "dir") {
                                    list.push({ label: "Preview Contents", action: "preview_folder", svg: "M1 12 S5 4 12 4 S23 12 23 12 S19 20 12 20 S1 12 1 12 Z M12 9 A3 3 0 1 0 12 15 A3 3 0 1 0 12 9" });
                                    list.push({ label: "Customize Folder", action: "customize_folder", svg: "M12 2 A10 10 0 0 0 12 22 A2 2 0 0 0 14 20 L14 19 A2 2 0 0 1 16 17 L18 17 A4 4 0 0 0 22 13 A10 10 0 0 0 12 2 Z" });
                                }
                                list.push({ label: "Rename", action: "rename", svg: "M12 20 L21 20 M16.5 3.5 A2.1 2.1 0 0 1 19.5 6.5 L7 19 L3 20 L4 16 Z" });
                                list.push({ label: "Properties", action: "properties", svg: "M12 16 L12 12 M12 8 L12.01 8 M22 12 A10 10 0 1 1 2 12 A10 10 0 1 1 22 12 Z" });
                                list.push({ label: "Move to Trash", action: "trash", danger: true, svg: "M3 6 L21 6 M8 6 L8 4 L16 4 L16 6 M19 6 L18 20 L6 20 L5 6" });
                            }
                            return list;
                        }
                        return [
                            { label: "New Folder", action: "new_folder", svg: "M22 19 A2 2 0 0 1 20 21 L4 21 A2 2 0 0 1 2 19 L2 5 A2 2 0 0 1 4 3 L9 3 L11 6 L20 6 A2 2 0 0 1 22 8 Z M12 11 L12 17 M9 14 L15 14" },
                            { label: "Open Terminal Here", action: "terminal", svg: "M4 17 L10 11 L4 5 M12 19 L20 19" },
                            { label: "Change Wallpaper", action: "wallpaper", svg: "M21 19 L3 19 L3 5 L21 5 Z M3 15 L8 10 L13 15 M14 14 L17 11 L21 15" },
                            { label: "Auto-Arrange Icons", action: "reset_layout", svg: "M4 4 L10 4 L10 10 L4 10 Z M14 4 L20 4 L20 10 L14 10 Z M4 14 L10 14 L10 20 L4 20 Z M14 14 L20 14 L20 20 L14 20 Z" },
                            { label: "Refresh Desktop", action: "refresh", svg: "M23 4 L23 10 L17 10 M20.49 15 A9 9 0 1 1 18.37 5.64 L23 10" }
                        ];
                    }

                    delegate: Rectangle {
                        required property var modelData
                        width: dCtxCol.width
                        height: 34
                        radius: 11
                        color: dCtxRowM.containsMouse ? (modelData.danger ? "#28FB7185" : shellRoot.themeAccentSoft) : "transparent"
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
                            id: dCtxRowM
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                const act = modelData.action;
                                const entry = shellRoot.desktopMenuEntry;
                                shellRoot.desktopMenuOpen = false;
                                if (act === "open" && entry) {
                                    shellRoot.openDesktopEntry(entry);
                                } else if (act === "preview_folder" && entry) {
                                    const pos = desktopCanvas.layoutMap[entry.path];
                                    shellRoot.openFolderPreview(entry.path, entry.label, pos ? (pos.x + 106) : shellRoot.desktopMenuX, pos ? pos.y : shellRoot.desktopMenuY);
                                } else if (act === "new_folder") {
                                    shellRoot.promptModalMode = "new_folder";
                                    shellRoot.promptModalTitle = "Create New Folder";
                                    shellRoot.promptModalValue = "New Folder";
                                    shellRoot.promptModalTargetPath = "";
                                    shellRoot.promptModalIcon = "/usr/share/icons/ArcadeCandy/folders/blue.png";
                                    shellRoot.promptFolderPickerExpanded = false;
                                    shellRoot.promptModalOpen = true;
                                } else if (act === "customize_folder" && entry) {
                                    shellRoot.promptModalMode = "customize_folder";
                                    shellRoot.promptModalTitle = "Customize Folder";
                                    shellRoot.promptModalValue = entry.label;
                                    shellRoot.promptModalTargetPath = entry.path;
                                    shellRoot.promptModalIcon = entry.iconPath || "/usr/share/icons/ArcadeCandy/folders/blue.png";
                                    shellRoot.promptFolderPickerExpanded = true;
                                    shellRoot.promptModalOpen = true;
                                } else if (act === "rename" && entry) {
                                    shellRoot.promptModalMode = "rename";
                                    shellRoot.promptModalTitle = "Rename Item";
                                    const parts = entry.path.split("/");
                                    shellRoot.promptModalValue = parts[parts.length - 1] || entry.label;
                                    shellRoot.promptModalTargetPath = entry.path;
                                    shellRoot.promptFolderPickerExpanded = false;
                                    shellRoot.promptModalOpen = true;
                                } else if (act === "properties" && entry) {
                                    shellRoot.openDesktopProperties(entry);
                                } else if (act === "empty_trash") {
                                    Quickshell.execDetached(["sh", "-c", "rm -rf \"$HOME/.local/share/Trash/files/\"* \"$HOME/.local/share/Trash/info/\"* 2>/dev/null || true"]);
                                    shellRoot.refreshDesktopDelayed();
                                } else if (act === "trash" && entry) {
                                    const sel = (shellRoot.selectedDesktopPaths || []).filter(p => p && p !== "arcade://installer");
                                    const targets = (sel.length > 1 && sel.indexOf(entry.path) !== -1) ? sel : [entry.path];
                                    shellRoot.confirmModalTargets = targets;
                                    shellRoot.confirmModalTargetPath = targets[0];
                                    if (targets.length === 1) {
                                        shellRoot.confirmModalTitle = "Move to Trash?";
                                        shellRoot.confirmModalMessage = "Are you sure you want to move \"" + entry.label + "\" to the Trash?";
                                    } else {
                                        shellRoot.confirmModalTitle = "Move " + targets.length + " Items to Trash?";
                                        shellRoot.confirmModalMessage = "Are you sure you want to move these " + targets.length + " selected items to the Trash?";
                                    }
                                    shellRoot.confirmModalOpen = true;
                                } else if (act === "terminal") {
                                    Quickshell.execDetached(["sh", "-c", "cd \"$HOME/Desktop\" && nohup kgx >/dev/null 2>&1 &"]);
                                } else if (act === "wallpaper") {
                                    shellRoot.openWallpaperPicker();
                                } else if (act === "reset_layout") {
                                    shellRoot.desktopPositions = ({});
                                    shellRoot.saveDesktopPositions();
                                } else if (act === "refresh") {
                                    shellRoot.refreshDesktopNow();
                                }
                            }
                        }
                    }
                }

                // Desktop Icon Size Selector (Small / Medium / Large)
                Rectangle {
                    visible: !shellRoot.desktopMenuEntry
                    width: dCtxCol.width
                    height: 1
                    color: shellRoot.themeRim
                }

                Row {
                    visible: !shellRoot.desktopMenuEntry
                    width: dCtxCol.width
                    height: 32
                    spacing: 4

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        leftPadding: 10
                        text: "Icons"
                        color: shellRoot.themeTextMuted
                        font.family: shellRoot.uiFont
                        font.pixelSize: 11
                        font.weight: Font.SemiBold
                        width: 48
                    }

                    Repeater {
                        model: [
                            { label: "S", size: 36 },
                            { label: "M", size: 48 },
                            { label: "L", size: 64 }
                        ]
                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool isCur: shellRoot.desktopIconSize === modelData.size
                            anchors.verticalCenter: parent.verticalCenter
                            width: 46
                            height: 24
                            radius: 8
                            color: isCur ? shellRoot.themeAccentSoft : (szM.containsMouse ? shellRoot.themePillHover : shellRoot.themePillBg)
                            border.width: isCur ? 1 : 0
                            border.color: shellRoot.themeAccent

                            Text {
                                anchors.centerIn: parent
                                text: modelData.label
                                color: shellRoot.themeTextPrimary
                                font.family: shellRoot.uiFont
                                font.pixelSize: 11
                                font.weight: Font.SemiBold
                            }

                            MouseArea {
                                id: szM
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: shellRoot.desktopIconSize = modelData.size
                            }
                        }
                    }
                }

                // Sort By & Arrange Controls (Name/Type, Col/Row)
                Row {
                    visible: !shellRoot.desktopMenuEntry
                    width: dCtxCol.width
                    height: 30
                    spacing: 4

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        leftPadding: 10
                        text: "Sort"
                        color: shellRoot.themeTextMuted
                        font.family: shellRoot.uiFont
                        font.pixelSize: 11
                        font.weight: Font.SemiBold
                        width: 48
                    }

                    Repeater {
                        model: [
                            { label: "Name", key: "name" },
                            { label: "Folders", key: "type" }
                        ]
                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool isCur: shellRoot.desktopSortBy === modelData.key
                            anchors.verticalCenter: parent.verticalCenter
                            width: 72
                            height: 24
                            radius: 8
                            color: isCur ? shellRoot.themeAccentSoft : (srtM.containsMouse ? shellRoot.themePillHover : shellRoot.themePillBg)
                            border.width: isCur ? 1 : 0
                            border.color: shellRoot.themeAccent

                            Text {
                                anchors.centerIn: parent
                                text: modelData.label
                                color: shellRoot.themeTextPrimary
                                font.family: shellRoot.uiFont
                                font.pixelSize: 11
                                font.weight: Font.SemiBold
                            }

                            MouseArea {
                                id: srtM
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    shellRoot.desktopSortBy = modelData.key;
                                    shellRoot.refreshDesktopNow();
                                }
                            }
                        }
                    }
                }

                Row {
                    visible: !shellRoot.desktopMenuEntry
                    width: dCtxCol.width
                    height: 30
                    spacing: 4

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        leftPadding: 10
                        text: "Grid"
                        color: shellRoot.themeTextMuted
                        font.family: shellRoot.uiFont
                        font.pixelSize: 11
                        font.weight: Font.SemiBold
                        width: 48
                    }

                    Repeater {
                        model: [
                            { label: "Cols", key: "columns" },
                            { label: "Rows", key: "rows" }
                        ]
                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool isCur: shellRoot.desktopArrange === modelData.key
                            anchors.verticalCenter: parent.verticalCenter
                            width: 72
                            height: 24
                            radius: 8
                            color: isCur ? shellRoot.themeAccentSoft : (arrM.containsMouse ? shellRoot.themePillHover : shellRoot.themePillBg)
                            border.width: isCur ? 1 : 0
                            border.color: shellRoot.themeAccent

                            Text {
                                anchors.centerIn: parent
                                text: modelData.label
                                color: shellRoot.themeTextPrimary
                                font.family: shellRoot.uiFont
                                font.pixelSize: 11
                                font.weight: Font.SemiBold
                            }

                            MouseArea {
                                id: arrM
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: shellRoot.desktopArrange = modelData.key
                            }
                        }
                    }
                }
            }
        }

        // KDE-Style Floating Folder Preview Popup
        Rectangle {
            id: folderPreviewPopup
            visible: opacity > 0.01
            opacity: shellRoot.folderPreviewOpen ? 1 : 0
            x: Math.max(8, Math.min(desktopCanvas.width - width - 8, shellRoot.folderPreviewX))
            y: Math.max(8, Math.min(desktopCanvas.height - height - 8, shellRoot.folderPreviewY))
            width: 316
            height: Math.min(300, fpCol.implicitHeight + 24)
            radius: 20
            color: shellRoot.themeSurface
            border.width: 1
            border.color: shellRoot.themeRim
            antialiasing: true
            z: 28
            scale: shellRoot.folderPreviewOpen ? 1.0 : 0.92
            Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }

            MouseArea {
                anchors.fill: parent
                onPressed: mouse => mouse.accepted = true
            }

            Column {
                id: fpCol
                anchors.fill: parent
                anchors.margins: 12
                spacing: 10

                Row {
                    width: folderPreviewPopup.width - 24
                    spacing: 8

                    Text {
                        width: folderPreviewPopup.width - 80
                        elide: Text.ElideRight
                        text: shellRoot.folderPreviewTitle
                        color: shellRoot.themeTextPrimary
                        font.family: shellRoot.uiFont
                        font.pixelSize: 13
                        font.weight: Font.Bold
                    }

                    Text {
                        text: "Open"
                        color: shellRoot.themeAccent
                        font.family: shellRoot.uiFont
                        font.pixelSize: 12
                        font.weight: Font.SemiBold

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                shellRoot.folderPreviewOpen = false;
                                Quickshell.execDetached(["sh", "-c", "xdg-open \"" + shellRoot.folderPreviewPath + "\" >/dev/null 2>&1 &"]);
                            }
                        }
                    }
                }

                Text {
                    visible: shellRoot.folderPreviewItems.length === 0
                    width: folderPreviewPopup.width - 24
                    horizontalAlignment: Text.AlignHCenter
                    topPadding: 14
                    bottomPadding: 14
                    text: "Empty Folder"
                    color: shellRoot.themeTextMuted
                    font.family: shellRoot.uiFont
                    font.pixelSize: 12
                }

                Flickable {
                    visible: shellRoot.folderPreviewItems.length > 0
                    width: folderPreviewPopup.width - 24
                    height: Math.min(230, fpGrid.implicitHeight)
                    contentWidth: width
                    contentHeight: fpGrid.implicitHeight
                    clip: true

                    Grid {
                        id: fpGrid
                        width: parent.width
                        columns: 3
                        spacing: 8

                        Repeater {
                            model: shellRoot.folderPreviewItems

                            delegate: Rectangle {
                                required property var modelData
                                width: (fpGrid.width - 16) / 3
                                height: 68
                                radius: 10
                                color: fpItemM.containsMouse ? shellRoot.themePillHover : "transparent"

                                Column {
                                    anchors.centerIn: parent
                                    spacing: 4

                                    Image {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        width: 34
                                        height: 34
                                        source: modelData.iconPath ? ("file://" + shellRoot.themedIconPath(modelData.iconPath)) : ""
                                        fillMode: Image.PreserveAspectFit
                                        smooth: true
                                        visible: status === Image.Ready
                                    }

                                    VectorIcon {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        visible: !modelData.iconPath
                                        iconSize: 24
                                        strokeColor: modelData.kind === "dir" ? "#60A5FA" : shellRoot.themeTextPrimary
                                        svgPath: modelData.kind === "dir"
                                            ? "M 3 7 L 3 19 L 21 19 L 21 9 L 12 9 L 10 7 Z"
                                            : "M 6 3 L 14 3 L 19 8 L 19 21 L 6 21 Z M 14 3 L 14 8 L 19 8"
                                    }

                                    Text {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        width: 82
                                        horizontalAlignment: Text.AlignHCenter
                                        elide: Text.ElideRight
                                        text: modelData.label
                                        color: shellRoot.themeTextPrimary
                                        font.family: shellRoot.uiFont
                                        font.pixelSize: 10
                                    }
                                }

                                MouseArea {
                                    id: fpItemM
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (modelData.kind === "dir") {
                                            shellRoot.openFolderPreview(modelData.path, modelData.label, folderPreviewPopup.x + 24, folderPreviewPopup.y + 24);
                                        } else {
                                            shellRoot.folderPreviewOpen = false;
                                            Quickshell.execDetached(["sh", "-c", "xdg-open \"" + modelData.path + "\" >/dev/null 2>&1 &"]);
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        Timer {
            id: desktopRefreshDelay
            interval: 220
            onTriggered: if (!desktopEntriesProc.running) desktopEntriesProc.running = true
        }
    }
}

