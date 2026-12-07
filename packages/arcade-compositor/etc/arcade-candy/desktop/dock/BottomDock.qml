import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../components"

// 8. Floating Bottom Dock (submerges to bottom edge in Dodge mode & reveals on bottom-edge hover even in fullscreen)
Scope {
    required property var shellRoot
    required property var targetScreen
    required property bool isPrimary

    Timer {
        id: dockLeaveTimer
        interval: 420
        onTriggered: shellRoot.dockEdgeHovered = false
    }

    // Invisible spacer window to reserve exact dock height in "Always visible" mode without pushing bottomDockWindow up
    PanelWindow {
        visible: isPrimary && shellRoot.dockVisibility === "always"
        screen: targetScreen
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Bottom
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Normal
        exclusiveZone: bottomActionDock.height + (shellRoot.dockFloating ? 14 : 0)
        mask: Region {}
        anchors { bottom: true; left: true; right: true }
        implicitHeight: 1
    }

    PanelWindow {
        id: bottomDockWindow
        readonly property bool dockSubmerged: (shellRoot.dockVisibility === "autohide" || (shellRoot.dockVisibility === "dodge" && shellRoot.isAppMaximized)) && !shellRoot.dockEdgeHovered && !shellRoot.dockSettingsOpen && !shellRoot.dockMenuOpen && !shellRoot.dockPreviewOpen
        visible: isPrimary
        screen: targetScreen
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore
        margins.bottom: dockSubmerged ? 0 : (shellRoot.dockFloating ? 14 : 8)
        margins.left: shellRoot.dockAlign === "left" ? 20 : 0
        margins.right: shellRoot.dockAlign === "right" ? 20 : 0
        anchors {
            bottom: true
            left: shellRoot.dockAlign === "left" || shellRoot.dockWidthMode === "fill"
            right: shellRoot.dockAlign === "right" || shellRoot.dockWidthMode === "fill"
        }
        implicitWidth: shellRoot.dockWidthMode === "fill" ? 1200 : Math.max(bottomActionDock.width + 64, 360)
        implicitHeight: dockSubmerged ? 12 : (shellRoot.dockIconSize + 84)

        // Always-active bottom-edge trigger strip (reveals submerged dock even over fullscreen windows)
        Item {
            id: edgeTriggerStrip
            anchors.bottom: parent.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.max(260, bottomActionDock.width)
            height: 12
            z: 60

            Rectangle {
                visible: bottomDockWindow.dockSubmerged
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 3
                anchors.horizontalCenter: parent.horizontalCenter
                width: 48
                height: 4
                radius: 2
                color: shellRoot.themeTextMuted
                opacity: 0.45
            }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.NoButton
                onEntered: {
                    dockLeaveTimer.stop();
                    shellRoot.dockEdgeHovered = true;
                }
            }
        }

        Item {
            id: bottomActionDock
            anchors.bottom: parent.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            width: shellRoot.dockWidthMode === "fill" ? (parent.width - 36) : (dockContentRow.implicitWidth + 28)
            height: shellRoot.dockIconSize + 24
            opacity: shellRoot.spotlightOpen ? 0 : (bottomDockWindow.dockSubmerged ? 0.0 : shellRoot.uiEnter)
            Behavior on opacity { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
            transform: Translate {
                y: bottomDockWindow.dockSubmerged ? (bottomActionDock.height + 24) : ((1.0 - shellRoot.uiEnter) * 48)
                Behavior on y { NumberAnimation { duration: 320; easing.type: Easing.OutQuint } }
            }

            Behavior on width { NumberAnimation { duration: 280; easing.type: Easing.OutQuint } }
            Behavior on height { NumberAnimation { duration: 260; easing.type: Easing.OutQuint } }

            HoverHandler {
                onHoveredChanged: {
                    if (hovered) {
                        dockLeaveTimer.stop();
                        shellRoot.dockEdgeHovered = true;
                    } else {
                        dockLeaveTimer.restart();
                    }
                }
            }

            WheelHandler {
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                onWheel: event => {
                    const step = event.angleDelta.y > 0 ? 3 : -3;
                    shellRoot.dockIconSize = Math.max(36, Math.min(68, shellRoot.dockIconSize + step));
                }
            }

            // Liquid CornerFillets merge the docked bar seamlessly into the 8px bottom border
            CornerFillet {
                visible: !shellRoot.dockFloating
                anchors.bottom: parent.bottom
                anchors.right: dockBg.left
                filletSize: 16
                fillColor: dockBg.color
                rotation: 180
            }
            CornerFillet {
                visible: !shellRoot.dockFloating
                anchors.bottom: parent.bottom
                anchors.left: dockBg.right
                filletSize: 16
                fillColor: dockBg.color
                rotation: 270
            }

            Rectangle {
                id: dockBg
                anchors.fill: parent
                radius: shellRoot.dockFloating ? 24 : 20
                color: !shellRoot.dockFloating ? shellRoot.themeSurfaceSolid : (shellRoot.dockTranslucent ? shellRoot.themeSurface : shellRoot.themeSurfaceSolid)
                border.width: shellRoot.dockFloating ? 1 : 0
                border.color: shellRoot.themeRim

                // Flatten bottom edge when merged with the 8px bottom screen border
                Rectangle {
                    visible: !shellRoot.dockFloating
                    anchors.bottom: parent.bottom
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: 22
                    color: dockBg.color
                }
                antialiasing: true

                // Subtle macOS Liquid Glass top inner highlight sheen
                Rectangle {
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.topMargin: 1
                    anchors.leftMargin: parent.radius * 0.65
                    anchors.rightMargin: parent.radius * 0.65
                    height: 1
                    color: shellRoot.isDarkTheme ? "#28FFFFFF" : "#66FFFFFF"
                }

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.RightButton
                    onClicked: mouse => {
                        if (mouse.button === Qt.RightButton) {
                            shellRoot.closeAllPopups();
                            shellRoot.dockSettingsOpen = !shellRoot.dockSettingsOpen;
                        }
                    }
                }

                Row {
                    id: dockContentRow
                    anchors.centerIn: parent
                    spacing: 14

                    Repeater {
                        model: shellRoot.dockItems

                        delegate: Item {
                            id: appDelegate
                            required property var modelData
                            readonly property bool isRunning: Boolean(modelData.toplevel)
                            readonly property bool isActive: Boolean(modelData.toplevel && modelData.toplevel.activated)
                            readonly property bool isMinimized: Boolean(modelData.toplevel && modelData.toplevel.minimized)
                            readonly property bool isLaunching: {
                                const c = (modelData.appClass || "").toLowerCase();
                                const e = (modelData.execCmd || "").toLowerCase();
                                return Boolean((c && shellRoot.launchingApps[c]) || (e && shellRoot.launchingApps[e]));
                            }
                            width: shellRoot.dockIconSize + 10
                            height: shellRoot.dockIconSize + 12
                            Behavior on width { NumberAnimation { duration: 260; easing.type: Easing.OutQuint } }
                            Behavior on height { NumberAnimation { duration: 260; easing.type: Easing.OutQuint } }

                            SequentialAnimation {
                                id: launchBounceAnim
                                loops: Animation.Infinite
                                running: appDelegate.isLaunching && !appDelegate.isRunning
                                onStopped: iconTile.lampY = 0
                                NumberAnimation { target: iconTile; property: "lampY"; to: -18; duration: 200; easing.type: Easing.OutQuad }
                                NumberAnimation { target: iconTile; property: "lampY"; to: 0; duration: 280; easing.type: Easing.OutBounce }
                                PauseAnimation { duration: 110 }
                            }

                            // Report dock icon geometry to Wayfire for squeezimize magic-lamp animation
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

                            Rectangle {
                                opacity: (appMouse.containsMouse && !shellRoot.dockPreviewOpen) ? 1 : 0
                                visible: opacity > 0.01
                                Behavior on opacity { NumberAnimation { duration: 120 } }
                                anchors.bottom: parent.top
                                anchors.bottomMargin: 12
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: Math.min(168, tooltipText.implicitWidth + 20)
                                height: 26
                                radius: 13
                                color: shellRoot.themeSurfaceSolid
                                border.width: 1
                                border.color: shellRoot.themeRim
                                z: 20

                                Text {
                                    id: tooltipText
                                    anchors.centerIn: parent
                                    width: Math.min(148, implicitWidth)
                                    elide: Text.ElideRight
                                    horizontalAlignment: Text.AlignHCenter
                                    text: appDelegate.modelData.title
                                    font.family: shellRoot.uiFont
                                    font.pixelSize: 11
                                    font.weight: Font.Medium
                                    color: shellRoot.themeTextPrimary
                                }
                            }

                            onIsMinimizedChanged: {
                                if (isRunning) {
                                    if (isMinimized) genieAbsorbAnim.restart();
                                    else genieRestoreAnim.restart();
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

                            Item {
                                id: iconTile
                                property real lampY: 0
                                property real dragX: 0
                                property real hoverY: appMouse.dragging ? -8 : (appMouse.containsMouse ? (shellRoot.dockMagnify ? -7 : -3) : 0)
                                Behavior on hoverY { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                                Behavior on dragX { enabled: !appMouse.dragging; NumberAnimation { duration: 240; easing.type: Easing.OutQuint } }
                                property real lampScale: 1.0
                                z: appMouse.dragging ? 40 : 1
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.top: parent.top
                                anchors.topMargin: 2
                                width: shellRoot.dockIconSize
                                height: shellRoot.dockIconSize
                                opacity: appMouse.dragging ? 0.92 : (appDelegate.isMinimized ? 0.62 : 1.0)
                                scale: lampScale * (appMouse.dragging ? 1.26 : (appMouse.pressed ? 0.90 : (appMouse.containsMouse ? (shellRoot.dockMagnify ? 1.22 : 1.08) : 1.0)))
                                transform: Translate { x: iconTile.dragX; y: iconTile.lampY + iconTile.hoverY }
                                Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutBack; easing.overshoot: 1.15 } }

                                // macOS-style dark/light squircle for fallback/system icons; transparent for pre-styled ArcadeCandy icons
                                Rectangle {
                                    anchors.fill: parent
                                    radius: Math.round(shellRoot.dockIconSize * 0.24)
                                    readonly property bool hasArcadeTile: Boolean(appDelegate.modelData.iconPath && appDelegate.modelData.iconPath.indexOf("/ArcadeCandy/") !== -1)
                                    color: !hasArcadeTile
                                        ? (shellRoot.isDarkTheme ? "#121216" : "#FFFFFF")
                                        : (appMouse.containsMouse ? "#1EFFFFFF" : "transparent")
                                    border.width: !hasArcadeTile ? 1 : 0
                                    border.color: appDelegate.isActive ? shellRoot.themeAccent : (shellRoot.isDarkTheme ? "#28FFFFFF" : "#18000000")

                                    Image {
                                        id: dockImg
                                        anchors.centerIn: parent
                                        width: shellRoot.dockIconSize * 0.88
                                        height: shellRoot.dockIconSize * 0.88
                                        source: appDelegate.modelData.iconPath ? ("file://" + shellRoot.themedIconPath(appDelegate.modelData.iconPath)) : ""
                                        sourceSize.width: 128
                                        sourceSize.height: 128
                                        fillMode: Image.PreserveAspectFit
                                        smooth: true
                                        visible: status === Image.Ready
                                    }

                                    VectorIcon {
                                        anchors.centerIn: parent
                                        iconSize: shellRoot.dockIconSize * 0.56
                                        strokeColor: shellRoot.themeTextPrimary
                                        svgPath: shellRoot.fallbackSvgForApp(appDelegate.modelData.appClass, appDelegate.modelData.title)
                                        visible: dockImg.status !== Image.Ready
                                    }
                                }
                            }

                            // Window count badge when multiple windows of the same app are open
                            Rectangle {
                                visible: shellRoot.dockShowBadge && appDelegate.modelData.toplevels && appDelegate.modelData.toplevels.length > 1
                                anchors.top: iconTile.top
                                anchors.right: iconTile.right
                                anchors.topMargin: -3
                                anchors.rightMargin: -4
                                width: 17
                                height: 17
                                radius: 9
                                color: shellRoot.themeAccent
                                border.width: 1
                                border.color: shellRoot.themeSurfaceSolid
                                z: 45

                                Text {
                                    anchors.centerIn: parent
                                    text: appDelegate.modelData.toplevels ? appDelegate.modelData.toplevels.length : ""
                                    color: "#FFFFFF"
                                    font.family: shellRoot.uiFont
                                    font.pixelSize: 10
                                    font.weight: Font.Bold
                                }
                            }

                            Rectangle {
                                visible: appDelegate.isRunning
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: 1
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: appDelegate.isActive ? 14 : 5
                                height: 4
                                radius: 2
                                color: appDelegate.isActive ? shellRoot.themeAccent : shellRoot.themeTextMuted
                                Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                            }

                            MouseArea {
                                id: appMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                cursorShape: dragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                                property real pressX: 0
                                property bool dragging: false
                                onEntered: {
                                    dockPreviewCloseTimer.stop();
                                    if (appDelegate.modelData.toplevels && appDelegate.modelData.toplevels.length > 0 && !shellRoot.dockMenuOpen && !shellRoot.dockSettingsOpen) {
                                        shellRoot.dockPreviewItem = appDelegate.modelData;
                                        shellRoot.dockPreviewOpen = true;
                                    }
                                }
                                onExited: {
                                    dockPreviewCloseTimer.restart();
                                }
                                onPressed: mouse => {
                                    pressX = mouse.x;
                                    dragging = false;
                                    iconTile.dragX = 0;
                                }
                                onPositionChanged: mouse => {
                                    if (!(mouse.buttons & Qt.LeftButton) || !appDelegate.modelData.isPinned) return;
                                    if (!dragging && Math.abs(mouse.x - pressX) > 10)
                                        dragging = true;
                                    if (!dragging) return;
                                    iconTile.dragX = Math.max(-24, Math.min(24, (mouse.x - pressX) * 0.45));
                                    const posInRow = appMouse.mapToItem(dockContentRow, mouse.x, 0).x;
                                    const slotW = shellRoot.dockIconSize + 10 + dockContentRow.spacing;
                                    const targetIdx = Math.max(0, Math.min(shellRoot.pinnedApps.length - 1, Math.floor(posInRow / slotW)));
                                    if (targetIdx !== appDelegate.modelData.pinnedIndex) {
                                        iconTile.dragX = 0;
                                        shellRoot.movePinnedApp(appDelegate.modelData.pinnedIndex, targetIdx - appDelegate.modelData.pinnedIndex);
                                    }
                                }
                                onReleased: {
                                    iconTile.dragX = 0;
                                }
                                onClicked: mouse => {
                                    if (dragging) {
                                        dragging = false;
                                        return;
                                    }
                                    if (mouse.button === Qt.RightButton) {
                                        const winLeft = shellRoot.dockAlign === "left" ? 20
                                            : (shellRoot.dockAlign === "right" ? (targetScreen.width - 20 - bottomDockWindow.width)
                                                : ((targetScreen.width - bottomDockWindow.width) / 2));
                                        const pt = appDelegate.mapToItem(bottomDockWindow.contentItem, appDelegate.width / 2, 0);
                                        shellRoot.dockMenuX = Math.round(winLeft + pt.x);
                                        shellRoot.dockMenuItem = appDelegate.modelData;
                                        shellRoot.dockMenuIndex = appDelegate.modelData.pinnedIndex;
                                        shellRoot.dockMenuOpen = true;
                                        return;
                                    }
                                    shellRoot.dockMenuOpen = false;
                                    if (!appDelegate.isRunning && appDelegate.modelData.execCmd && appDelegate.modelData.appClass !== "arcade-connect") {
                                        shellRoot.markAppLaunching(appDelegate.modelData.appClass || appDelegate.modelData.execCmd);
                                    }
                                    shellRoot.handleDockClick(appDelegate.modelData);
                                }
                            }
                        }
                    }

                    // Subtle separator before Menu button
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 1
                        height: shellRoot.dockIconSize * 0.7
                        color: shellRoot.themeRim
                    }

                    // SVG 2x2 Grid Menu Button
                    Item {
                        width: shellRoot.dockIconSize + 10
                        height: shellRoot.dockIconSize + 12

                        Rectangle {
                            opacity: menuBtnMouse.containsMouse ? 1 : 0
                            visible: opacity > 0.01
                            Behavior on opacity { NumberAnimation { duration: 120 } }
                            anchors.bottom: parent.top
                            anchors.bottomMargin: 12
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: menuTipTxt.implicitWidth + 20
                            height: 26
                            radius: 13
                            color: shellRoot.themeSurfaceSolid
                            border.width: 1
                            border.color: shellRoot.themeRim
                            z: 20

                            Text {
                                id: menuTipTxt
                                anchors.centerIn: parent
                                text: "Applications"
                                font.family: shellRoot.uiFont
                                font.pixelSize: 11
                                font.weight: Font.Medium
                                color: shellRoot.themeTextPrimary
                            }
                        }

                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.top: parent.top
                            anchors.topMargin: 2
                            width: shellRoot.dockIconSize
                            height: shellRoot.dockIconSize
                            radius: 12
                            color: shellRoot.appMenuOpen ? shellRoot.themeAccentSoft : (menuBtnMouse.containsMouse ? shellRoot.themePillBg : "#16FFFFFF")
                            border.width: 1
                            border.color: shellRoot.appMenuOpen ? shellRoot.themeAccent : shellRoot.themeRim
                            scale: menuBtnMouse.pressed ? 0.92 : (menuBtnMouse.containsMouse ? 1.15 : 1.0)
                            Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutQuint } }

                            VectorIcon {
                                anchors.centerIn: parent
                                iconSize: shellRoot.dockIconSize * 0.54
                                strokeColor: shellRoot.appMenuOpen ? shellRoot.themeAccent : shellRoot.themeTextPrimary
                                svgPath: "M4 4 L10 4 L10 10 L4 10 Z M14 4 L20 4 L20 10 L14 10 Z M4 14 L10 14 L10 20 L4 20 Z M14 14 L20 14 L20 20 L14 20 Z"
                            }
                        }

                        MouseArea {
                            id: menuBtnMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: shellRoot.toggleLauncher()
                        }
                    }
                }
            }
        }
    }

}
