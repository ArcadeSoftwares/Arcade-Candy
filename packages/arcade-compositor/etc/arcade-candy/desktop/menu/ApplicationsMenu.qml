import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../components"

// macOS-Style Centered Applications Menu Popup (Dock Menu / Super+Space)
PanelWindow {
    id: menuWin
    required property var shellRoot
    required property var targetScreen
    required property bool isPrimary

    readonly property var combinedItems: shellRoot.launcherApps.concat(shellRoot.launcherSearchCmds)
    property bool sessionMenuExpanded: false
    property string hoveredActionLabel: ""

    visible: isPrimary && appMenuCard.opacity > 0.01
    screen: targetScreen
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: shellRoot.appMenuOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }

    onVisibleChanged: {
        if (visible) {
            menuWin.sessionMenuExpanded = false;
            menuWin.hoveredActionLabel = "";
            launcherInput.forceActiveFocus();
        }
    }

    Timer {
        id: sessionCloseTimer
        interval: 180
        onTriggered: menuWin.sessionMenuExpanded = false
    }

    // Click outside the Applications popup to dismiss
    MouseArea {
        anchors.fill: parent
        onClicked: shellRoot.appMenuOpen = false
    }

    Item {
        id: appMenuCard
        anchors.centerIn: parent
        property bool _entered: false
        Component.onCompleted: Qt.callLater(function() { _entered = true; })
        readonly property bool isOpen: shellRoot.appMenuOpen && _entered
        anchors.verticalCenterOffset: isOpen ? -16 : 18
        width: 820
        height: 560
        scale: isOpen ? 1.0 : 0.90
        opacity: isOpen ? 1.0 : 0.0

        Behavior on anchors.verticalCenterOffset { NumberAnimation { duration: 320; easing.type: Easing.OutQuint } }
        Behavior on scale { NumberAnimation { duration: 320; easing.type: Easing.OutQuint } }
        Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

        // Subtle macOS-style outer shadow halo
        Rectangle {
            anchors.fill: parent
            anchors.margins: -1
            radius: 27
            color: "transparent"
            border.width: 2
            border.color: shellRoot.isDarkTheme ? "#45000000" : "#1A000000"
        }

        Rectangle {
            id: launcherBody
            anchors.fill: parent
            radius: 26
            color: shellRoot.themeSurfaceSolid
            border.width: 1
            border.color: shellRoot.themeRim
            clip: true

            // Crisp inner macOS top highlight rim
            Rectangle {
                anchors.fill: parent
                anchors.margins: 1
                radius: 25
                color: "transparent"
                border.width: 1
                border.color: shellRoot.isDarkTheme ? "#18FFFFFF" : "#66FFFFFF"
            }

            // Swallow background clicks inside Applications popup
            MouseArea {
                anchors.fill: parent
                onPressed: mouse => mouse.accepted = true
            }

            // Top Search Header
            Item {
                id: searchHeader
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: 62

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 22
                    anchors.rightMargin: 20
                    spacing: 14

                    // App Grid / Launchpad icon badge
                    Rectangle {
                        Layout.preferredWidth: 30
                        Layout.preferredHeight: 30
                        Layout.alignment: Qt.AlignVCenter
                        radius: 9
                        color: shellRoot.themeAccentSoft
                        border.width: 1
                        border.color: shellRoot.themeAccent

                        VectorIcon {
                            anchors.centerIn: parent
                            iconSize: 15
                            strokeColor: shellRoot.themeAccent
                            svgPath: "M4 4 L10 4 L10 10 L4 10 Z M14 4 L20 4 L20 10 L14 10 Z M4 14 L10 14 L10 20 L4 20 Z M14 14 L20 14 L20 20 L14 20 Z"
                        }
                    }

                    TextInput {
                        id: launcherInput
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignVCenter
                        color: shellRoot.themeTextPrimary
                        font.family: shellRoot.uiFont
                        font.pixelSize: 22
                        font.weight: Font.Medium
                        selectionColor: shellRoot.themeAccentSoft
                        text: shellRoot.appSearchQuery
                        onTextChanged: {
                            shellRoot.appSearchQuery = text;
                            shellRoot.launcherSelectedIndex = 0;
                        }

                        Keys.onLeftPressed: event => {
                            if (menuWin.combinedItems.length > 0) {
                                shellRoot.launcherSelectedIndex = Math.max(0, shellRoot.launcherSelectedIndex - 1);
                                event.accepted = true;
                            }
                        }
                        Keys.onRightPressed: event => {
                            if (menuWin.combinedItems.length > 0) {
                                shellRoot.launcherSelectedIndex = Math.min(menuWin.combinedItems.length - 1, shellRoot.launcherSelectedIndex + 1);
                                event.accepted = true;
                            }
                        }
                        Keys.onTabPressed: event => {
                            if (menuWin.combinedItems.length > 0) {
                                shellRoot.launcherSelectedIndex = (shellRoot.launcherSelectedIndex + 1) % menuWin.combinedItems.length;
                                event.accepted = true;
                            }
                        }
                        Keys.onBacktabPressed: event => {
                            if (menuWin.combinedItems.length > 0) {
                                shellRoot.launcherSelectedIndex = (shellRoot.launcherSelectedIndex - 1 + menuWin.combinedItems.length) % menuWin.combinedItems.length;
                                event.accepted = true;
                            }
                        }
                        Keys.onUpPressed: {
                            if (menuWin.combinedItems.length > 0) {
                                const step = shellRoot.launcherSelectedIndex >= shellRoot.launcherApps.length ? 3 : 6;
                                shellRoot.launcherSelectedIndex = Math.max(0, shellRoot.launcherSelectedIndex - step);
                            }
                        }
                        Keys.onDownPressed: {
                            if (menuWin.combinedItems.length > 0) {
                                const step = shellRoot.launcherSelectedIndex >= shellRoot.launcherApps.length ? 3 : 6;
                                shellRoot.launcherSelectedIndex = Math.min(menuWin.combinedItems.length - 1, shellRoot.launcherSelectedIndex + step);
                            }
                        }
                        Keys.onReturnPressed: {
                            if (menuWin.combinedItems.length > 0) {
                                const idx = Math.max(0, Math.min(menuWin.combinedItems.length - 1, shellRoot.launcherSelectedIndex));
                                shellRoot.executeLauncherItem(menuWin.combinedItems[idx]);
                            }
                        }
                        Keys.onEscapePressed: shellRoot.appMenuOpen = false

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Applications"
                            color: shellRoot.themeTextMuted
                            font.family: shellRoot.uiFont
                            font.pixelSize: 22
                            font.weight: Font.Medium
                            visible: parent.text.length === 0
                        }
                    }

                    // Subtle app count pill
                    Rectangle {
                        Layout.alignment: Qt.AlignVCenter
                        height: 24
                        width: appCountLbl.implicitWidth + 18
                        radius: 12
                        color: shellRoot.themePillBg
                        border.width: 1
                        border.color: shellRoot.themeRim

                        Text {
                            id: appCountLbl
                            anchors.centerIn: parent
                            text: shellRoot.launcherApps.length + (shellRoot.launcherApps.length === 1 ? " app" : " apps")
                            color: shellRoot.themeTextMuted
                            font.family: shellRoot.uiFont
                            font.pixelSize: 11
                            font.weight: Font.Medium
                        }
                    }

                    // Clear search button
                    Rectangle {
                        visible: shellRoot.appSearchQuery.length > 0
                        Layout.preferredWidth: 26
                        Layout.preferredHeight: 26
                        Layout.alignment: Qt.AlignVCenter
                        radius: 13
                        color: clearM.containsMouse ? shellRoot.themePillHover : shellRoot.themePillBg
                        border.width: 1
                        border.color: shellRoot.themeRim

                        VectorIcon {
                            anchors.centerIn: parent
                            iconSize: 12
                            strokeColor: shellRoot.themeTextMuted
                            svgPath: "M18 6 L6 18 M6 6 L18 18"
                        }
                        MouseArea {
                            id: clearM
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                shellRoot.appSearchQuery = "";
                                launcherInput.forceActiveFocus();
                            }
                        }
                    }
                }
            }

            // Subtle divider under search header
            Rectangle {
                id: searchDivider
                anchors.top: searchHeader.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                height: 1
                color: shellRoot.themeRim
            }

            // Category Filter Pills Row
            Flickable {
                id: categoryBar
                anchors.top: searchDivider.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: 20
                anchors.rightMargin: 20
                height: 46
                contentWidth: Math.max(width, catRow.implicitWidth)
                clip: true
                interactive: contentWidth > width

                Row {
                    id: catRow
                    anchors.centerIn: parent
                    spacing: 8

                    Repeater {
                        model: shellRoot.launcherCategories
                        delegate: Rectangle {
                            required property string modelData
                            readonly property bool active: shellRoot.launcherCategory === modelData
                            height: 28
                            width: catLbl.implicitWidth + 24
                            radius: 14
                            color: active ? shellRoot.themePillHover : (catM.containsMouse ? shellRoot.themePillHover : "transparent")
                            border.width: 1
                            border.color: active ? shellRoot.themeAccent : shellRoot.themeRim

                            Text {
                                id: catLbl
                                anchors.centerIn: parent
                                text: modelData
                                color: active ? shellRoot.themeTextPrimary : shellRoot.themeTextMuted
                                font.family: shellRoot.uiFont
                                font.pixelSize: 11
                                font.weight: active ? Font.SemiBold : Font.Medium
                            }

                            MouseArea {
                                id: catM
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    shellRoot.launcherCategory = modelData;
                                    shellRoot.launcherSelectedIndex = 0;
                                    launcherInput.forceActiveFocus();
                                }
                            }
                        }
                    }
                }
            }

            // macOS Applications Icon Grid + Search System Utilities
            Flickable {
                id: appMenuScroll
                anchors.top: categoryBar.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: footerDivider.top
                anchors.leftMargin: 24
                anchors.rightMargin: 24
                anchors.bottomMargin: 10
                anchors.topMargin: 6
                contentWidth: width
                contentHeight: appMenuContent.implicitHeight
                clip: true

                Column {
                    id: appMenuContent
                    width: appMenuScroll.width
                    spacing: 16

                    Grid {
                        id: appMenuGrid
                        visible: shellRoot.launcherApps.length > 0
                        width: parent.width
                        columns: 6
                        columnSpacing: 12
                        rowSpacing: 12

                        Repeater {
                            model: shellRoot.launcherApps
                            delegate: Rectangle {
                                required property var modelData
                                required property int index
                                readonly property bool isKeyboardSelected: index === shellRoot.launcherSelectedIndex && shellRoot.appSearchQuery.length > 0
                                readonly property bool isHighlighted: appTileM.containsMouse || isKeyboardSelected
                                width: (appMenuGrid.width - 60) / 6
                                height: 104
                                radius: 16
                                color: isHighlighted ? shellRoot.themePillHover : "transparent"
                                border.width: isKeyboardSelected ? 1 : 0
                                border.color: shellRoot.themeRim
                                scale: appTileM.containsMouse ? 1.04 : 1.0
                                Behavior on color { ColorAnimation { duration: 100 } }
                                Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

                                Column {
                                    anchors.centerIn: parent
                                    width: parent.width - 10
                                    spacing: 8

                                    Rectangle {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        width: 60
                                        height: 60
                                        radius: 16
                                        color: appMenuImg.status === Image.Ready ? "transparent" : (shellRoot.isDarkTheme ? "#1C202B" : "#F3F4F6")
                                        border.width: appMenuImg.status === Image.Ready ? 0 : 1
                                        border.color: shellRoot.themeRim

                                        Image {
                                            id: appMenuImg
                                            anchors.centerIn: parent
                                            width: 52
                                            height: 52
                                            source: {
                                                const arcade = shellRoot.resolveArcadeIcon(modelData.desktopFile || "", modelData.name || "");
                                                const chosen = arcade || modelData.iconPath || "";
                                                return chosen ? ("file://" + shellRoot.themedIconPath(chosen)) : "";
                                            }
                                            sourceSize.width: 96
                                            sourceSize.height: 96
                                            fillMode: Image.PreserveAspectFit
                                            smooth: true
                                            visible: status === Image.Ready
                                        }

                                        VectorIcon {
                                            anchors.centerIn: parent
                                            iconSize: 28
                                            strokeColor: shellRoot.themeTextPrimary
                                            svgPath: shellRoot.fallbackSvgForApp(modelData.desktopFile || "", modelData.name)
                                            visible: appMenuImg.status !== Image.Ready
                                        }
                                    }

                                    Text {
                                        width: parent.width
                                        horizontalAlignment: Text.AlignHCenter
                                        elide: Text.ElideRight
                                        text: modelData.name
                                        color: shellRoot.themeTextPrimary
                                        font.family: shellRoot.uiFont
                                        font.pixelSize: 11
                                        font.weight: Font.Medium
                                    }
                                }

                                MouseArea {
                                    id: appTileM
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onEntered: shellRoot.launcherSelectedIndex = index
                                    onClicked: shellRoot.executeLauncherItem(modelData)
                                }
                            }
                        }
                    }

                    // Matching System Utilities (shown when searching)
                    Column {
                        visible: shellRoot.launcherSearchCmds.length > 0
                        width: parent.width
                        spacing: 10

                        Rectangle {
                            visible: shellRoot.launcherApps.length > 0
                            width: parent.width
                            height: 1
                            color: shellRoot.themeRim
                        }

                        Text {
                            text: "SYSTEM UTILITIES"
                            color: shellRoot.themeTextMuted
                            font.family: shellRoot.uiFont
                            font.pixelSize: 10
                            font.weight: Font.Bold
                            font.letterSpacing: 0.8
                        }

                        Grid {
                            width: parent.width
                            columns: 3
                            columnSpacing: 10
                            rowSpacing: 10

                            Repeater {
                                model: shellRoot.launcherSearchCmds
                                delegate: Rectangle {
                                    required property var modelData
                                    required property int index
                                    readonly property int globalIdx: shellRoot.launcherApps.length + index
                                    readonly property bool isHighlighted: globalIdx === shellRoot.launcherSelectedIndex || sysUtilM.containsMouse
                                    width: (appMenuContent.width - 20) / 3
                                    height: 50
                                    radius: 14
                                    color: isHighlighted ? shellRoot.themePillHover : shellRoot.themePillBg
                                    border.width: 1
                                    border.color: globalIdx === shellRoot.launcherSelectedIndex ? shellRoot.themeAccent : shellRoot.themeRim
                                    Behavior on color { ColorAnimation { duration: 100 } }

                                    Row {
                                        anchors.verticalCenter: parent.verticalCenter
                                        anchors.left: parent.left
                                        anchors.leftMargin: 12
                                        anchors.right: parent.right
                                        anchors.rightMargin: 10
                                        spacing: 10

                                        Rectangle {
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: 30
                                            height: 30
                                            radius: 9
                                            color: shellRoot.themeAccentSoft

                                            VectorIcon {
                                                anchors.centerIn: parent
                                                iconSize: 16
                                                strokeColor: shellRoot.themeAccent
                                                svgPath: modelData.svg
                                            }
                                        }

                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: parent.width - 42
                                            elide: Text.ElideRight
                                            text: modelData.name
                                            color: shellRoot.themeTextPrimary
                                            font.family: shellRoot.uiFont
                                            font.pixelSize: 12
                                            font.weight: Font.SemiBold
                                        }
                                    }

                                    MouseArea {
                                        id: sysUtilM
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onEntered: shellRoot.launcherSelectedIndex = globalIdx
                                        onClicked: shellRoot.executeLauncherItem(modelData)
                                    }
                                }
                            }
                        }
                    }
                }
            }

            Text {
                anchors.centerIn: appMenuScroll
                visible: menuWin.combinedItems.length === 0
                text: "No matching applications or utilities"
                color: shellRoot.themeTextMuted
                font.family: shellRoot.uiFont
                font.pixelSize: 13
            }

            // Footer divider
            Rectangle {
                id: footerDivider
                anchors.bottom: footerBar.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: 1
                color: shellRoot.themeRim
            }

            // macOS-Style Footer: Circular User Avatar + Quick Power/System Utility Actions
            Item {
                id: footerBar
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                height: 54

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 22
                    anchors.rightMargin: 22
                    spacing: 12

                    // Circular User Profile Picture + Username
                    Row {
                        Layout.alignment: Qt.AlignVCenter
                        spacing: 10

                        Rectangle {
                            id: avatarBadge
                            anchors.verticalCenter: parent.verticalCenter
                            width: 34
                            height: 34
                            radius: 17
                            color: shellRoot.themeAccentSoft
                            border.width: 1.5
                            border.color: shellRoot.themeAccent

                            Image {
                                id: userAvatarImg
                                anchors.fill: parent
                                anchors.margins: 2
                                source: shellRoot.userAvatarPath ? ("file://" + shellRoot.userAvatarPath) : ""
                                fillMode: Image.PreserveAspectCrop
                                smooth: true
                                visible: false
                            }

                            Rectangle {
                                id: userAvatarMask
                                anchors.fill: userAvatarImg
                                radius: width / 2
                                visible: false
                                layer.enabled: true
                            }

                            MultiEffect {
                                anchors.fill: userAvatarImg
                                source: userAvatarImg
                                maskEnabled: true
                                maskSource: userAvatarMask
                                visible: shellRoot.userAvatarPath !== "" && userAvatarImg.status === Image.Ready
                            }

                            Text {
                                anchors.centerIn: parent
                                visible: shellRoot.userAvatarPath === "" || userAvatarImg.status !== Image.Ready
                                text: (shellRoot.currentUser || "A").charAt(0).toUpperCase()
                                color: shellRoot.themeAccent
                                font.family: shellRoot.uiFont
                                font.pixelSize: 14
                                font.weight: Font.Bold
                            }
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: shellRoot.currentUser
                            color: shellRoot.themeTextPrimary
                            font.family: shellRoot.uiFont
                            font.pixelSize: 13
                            font.weight: Font.SemiBold
                        }
                    }

                    Item { Layout.fillWidth: true }

                    // Session Trigger Pill (expands vertically upward like System Menu on hover/click)
                    Rectangle {
                        id: sessionGroupPill
                        Layout.alignment: Qt.AlignVCenter
                        height: 34
                        width: 112
                        radius: 17
                        color: menuWin.sessionMenuExpanded || sessionBtnM.containsMouse ? shellRoot.themePillHover : shellRoot.themePillBg
                        border.width: 1
                        border.color: menuWin.sessionMenuExpanded ? shellRoot.themeAccent : shellRoot.themeRim
                        Behavior on color { ColorAnimation { duration: 150 } }

                        Row {
                            anchors.centerIn: parent
                            spacing: 7

                            VectorIcon {
                                anchors.verticalCenter: parent.verticalCenter
                                iconSize: 14
                                strokeColor: shellRoot.themeAccent
                                svgPath: "M18.36 6.64 A9 9 0 1 1 5.64 6.64 M12 2 L12 12"
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Session"
                                color: shellRoot.themeTextPrimary
                                font.family: shellRoot.uiFont
                                font.pixelSize: 12
                                font.weight: Font.SemiBold
                            }

                            VectorIcon {
                                anchors.verticalCenter: parent.verticalCenter
                                iconSize: 11
                                strokeColor: shellRoot.themeTextMuted
                                svgPath: menuWin.sessionMenuExpanded ? "M6 15 L12 9 L18 15" : "M6 9 L12 15 L18 9"
                            }
                        }

                        MouseArea {
                            id: sessionBtnM
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: {
                                sessionCloseTimer.stop();
                                menuWin.sessionMenuExpanded = true;
                            }
                            onExited: sessionCloseTimer.restart()
                            onClicked: menuWin.sessionMenuExpanded = !menuWin.sessionMenuExpanded
                        }
                    }
                }
            }

            // Vertical Expanding Session Drawer (Lock Screen, Change Session, Install, Restart, Shut Down)
            Rectangle {
                id: sessionDropdown
                readonly property var sessionItems: {
                    const list = [
                        { label: "Lock Screen", action: "lock", danger: false, svg: "M 6 11 L 18 11 L 18 20 L 6 20 Z M 8 11 L 8 7 A 4 4 0 0 1 16 7 L 16 11" },
                        { label: "Change Session", action: "session", danger: false, svg: "M9 21 L5 21 A2 2 0 0 1 3 19 L3 5 A2 2 0 0 1 5 3 L9 3 M16 17 L21 12 L16 7 M21 12 L9 12" },
                        { label: "Restart", action: "reboot", danger: false, svg: "M23 4 L23 10 L17 10 M20.49 15 A9 9 0 1 1 18.37 5.64 L23 10" },
                        { label: "Shut Down", action: "poweroff", danger: true, svg: "M18.36 6.64 A9 9 0 1 1 5.64 6.64 M12 2 L12 12" }
                    ];
                    if (shellRoot.isLiveBoot)
                        list.splice(2, 0, { label: "Install Arcade OS", action: "install", danger: false, svg: "M12 3 L12 15 M7 10 L12 15 L17 10 M4 19 L20 19" });
                    return list;
                }
                anchors.right: parent.right
                anchors.rightMargin: 22
                anchors.bottom: footerBar.top
                anchors.bottomMargin: 8
                width: 212
                height: menuWin.sessionMenuExpanded ? (sessionDropCol.implicitHeight + 16) : 0
                opacity: menuWin.sessionMenuExpanded ? 1.0 : 0.0
                visible: opacity > 0.01
                radius: 18
                color: shellRoot.themeSurfaceSolid
                border.width: 1
                border.color: shellRoot.themeRim
                clip: true
                z: 50

                Behavior on height { NumberAnimation { duration: 240; easing.type: Easing.OutQuint } }
                Behavior on opacity { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }

                HoverHandler {
                    onHoveredChanged: {
                        if (hovered)
                            sessionCloseTimer.stop();
                        else
                            sessionCloseTimer.restart();
                    }
                }

                Column {
                    id: sessionDropCol
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.margins: 8
                    spacing: 4

                    Repeater {
                        model: sessionDropdown.sessionItems
                        delegate: Rectangle {
                            required property var modelData
                            width: sessionDropCol.width
                            height: 36
                            radius: 11
                            color: sessItemM.containsMouse
                                ? (modelData.danger ? "#38FB7185" : shellRoot.themePillHover)
                                : "transparent"
                            Behavior on color { ColorAnimation { duration: 110 } }

                            Row {
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.left: parent.left
                                anchors.leftMargin: 10
                                spacing: 10

                                VectorIcon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    iconSize: 15
                                    strokeColor: modelData.danger && sessItemM.containsMouse ? "#FCA5A5" : shellRoot.themeTextPrimary
                                    svgPath: modelData.svg
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: modelData.label
                                    color: modelData.danger && sessItemM.containsMouse ? "#FCA5A5" : shellRoot.themeTextPrimary
                                    font.family: shellRoot.uiFont
                                    font.pixelSize: 12
                                    font.weight: Font.Medium
                                }
                            }

                            MouseArea {
                                id: sessItemM
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    menuWin.sessionMenuExpanded = false;
                                    shellRoot.executeLauncherItem({ isCommand: true, action: modelData.action });
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
