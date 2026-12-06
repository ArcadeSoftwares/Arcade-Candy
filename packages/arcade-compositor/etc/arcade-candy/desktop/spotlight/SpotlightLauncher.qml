import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../components"

// Bottom-Edge Liquid Spotlight (Ctrl+Space) — Applications + System Options + Theme/Wallpaper Drawers
PanelWindow {
    id: spotlightWin
    required property var shellRoot
    required property var targetScreen
    required property bool isPrimary
    required property var wallpapersProc
    required property var addWallpaperProc

    visible: isPrimary && spotlightCard.opacity > 0.01
    screen: targetScreen
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: shellRoot.spotlightOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors { bottom: true }
    margins.bottom: 8
    implicitWidth: 960
    implicitHeight: 456

    onVisibleChanged: {
        if (visible) {
            spotlightInput.forceActiveFocus();
            if (shellRoot.wallpapers.length === 0 && !wallpapersProc.running)
                wallpapersProc.running = true;
        }
    }

    Item {
        id: spotlightCard
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        readonly property int visibleRows: Math.min(6, shellRoot.spotlightResults.length)
        readonly property int visibleSectionHeight: {
            if (visibleRows === 0) return 0;
            let h = 0;
            let sawApp = false;
            let sawCmd = false;
            for (let i = 0; i < visibleRows; i++) {
                const isCmd = Boolean(shellRoot.spotlightResults[i].isCommand);
                if (!isCmd && !sawApp) {
                    sawApp = true;
                    h += 22;
                } else if (isCmd && !sawCmd) {
                    sawCmd = true;
                    h += (i > 0 ? 30 : 22);
                }
            }
            return h;
        }
        readonly property int targetHeight: shellRoot.isWallpaperMode
            ? 276
            : (shellRoot.isThemeMode ? 242 : (68 + (visibleRows > 0 ? (visibleRows * 52 + visibleSectionHeight + 16) : 44)))
        readonly property int bodyWidth: shellRoot.isWallpaperMode ? 916 : (shellRoot.isThemeMode ? 560 : 516)
        width: bodyWidth + 36
        height: shellRoot.spotlightOpen ? targetHeight : 0
        opacity: shellRoot.spotlightOpen ? 1 : 0
        clip: true

        Behavior on width { NumberAnimation { duration: 280; easing.type: Easing.OutQuint } }
        Behavior on height { NumberAnimation { duration: 280; easing.type: Easing.OutQuint } }
        Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

        // Liquid fillets curving smoothly into the 8px bottom border on both sides
        CornerFillet {
            anchors.bottom: parent.bottom
            anchors.right: spotlightBody.left
            filletSize: 18
            fillColor: shellRoot.themeSurfaceSolid
            rotation: 180
        }
        CornerFillet {
            anchors.bottom: parent.bottom
            anchors.left: spotlightBody.right
            filletSize: 18
            fillColor: shellRoot.themeSurfaceSolid
            rotation: 270
        }

        Rectangle {
            id: spotlightBody
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            width: spotlightCard.bodyWidth
            Behavior on width { NumberAnimation { duration: 280; easing.type: Easing.OutQuint } }
            radius: 22
            color: shellRoot.themeSurfaceSolid

            // Flatten bottom edge so it merges seamlessly with the 8px bottom border
            Rectangle {
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                height: 22
                color: shellRoot.themeSurfaceSolid
            }

            // Swallow background clicks inside Spotlight drawer so they never bubble through
            MouseArea {
                anchors.fill: parent
                onPressed: mouse => mouse.accepted = true
            }

            // Theme & Custom Color Picker Drawer ('theme')
            ThemePickerDrawer {
                shellRoot: spotlightWin.shellRoot
                visible: shellRoot.isThemeMode
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: spotlightSearchPill.top
                anchors.margins: 18
                anchors.bottomMargin: 10
            }

            // Caelestia-Style Horizontal Wallpaper Carousel + '+' Add Wallpaper Button
            WallpaperCarousel {
                id: wallpaperCarousel
                shellRoot: spotlightWin.shellRoot
                addWallpaperProc: spotlightWin.addWallpaperProc
                visible: shellRoot.isWallpaperMode
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: spotlightSearchPill.top
                anchors.topMargin: 12
                anchors.leftMargin: 16
                anchors.rightMargin: 16
                anchors.bottomMargin: 8
            }

            // Filtered Apps / System Options List (Spotlight)
            ListView {
                id: spotlightList
                visible: !shellRoot.isWallpaperMode && !shellRoot.isThemeMode
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: spotlightSearchPill.top
                anchors.topMargin: 12
                anchors.leftMargin: 14
                anchors.rightMargin: 14
                anchors.bottomMargin: 8
                spacing: 4
                clip: true
                model: shellRoot.spotlightResults
                currentIndex: shellRoot.spotlightSelectedIndex

                delegate: Column {
                    id: spotlightRowCol
                    required property var modelData
                    required property int index
                    readonly property bool isAppSectionStart: !modelData.isCommand && index === 0
                    readonly property bool isSystemSectionStart: Boolean(modelData.isCommand) && (index === 0 || !shellRoot.spotlightResults[index - 1].isCommand)
                    readonly property bool showSectionHeader: isAppSectionStart || isSystemSectionStart
                    readonly property bool isHighlighted: index === shellRoot.spotlightSelectedIndex || spotRowM.containsMouse
                    width: spotlightList.width
                    spacing: 0

                    // Section division header ("Applications" / "System Options")
                    Item {
                        visible: spotlightRowCol.showSectionHeader
                        width: parent.width
                        height: (spotlightRowCol.isSystemSectionStart && spotlightRowCol.index > 0) ? 30 : 22

                        Rectangle {
                            visible: spotlightRowCol.isSystemSectionStart && spotlightRowCol.index > 0
                            anchors.top: parent.top
                            anchors.topMargin: 4
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            height: 1
                            color: shellRoot.themeRim
                        }

                        Text {
                            anchors.left: parent.left
                            anchors.leftMargin: 12
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 4
                            text: spotlightRowCol.isSystemSectionStart ? "SYSTEM OPTIONS" : "APPLICATIONS"
                            color: shellRoot.themeTextMuted
                            font.family: shellRoot.uiFont
                            font.pixelSize: 10
                            font.weight: Font.Bold
                            font.letterSpacing: 0.8
                        }
                    }

                    Rectangle {
                        width: parent.width
                        height: 48
                        radius: 12
                        color: spotlightRowCol.isHighlighted ? shellRoot.themePillHover : "transparent"
                        Behavior on color { ColorAnimation { duration: 100 } }

                        Row {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.leftMargin: 12
                            anchors.right: parent.right
                            anchors.rightMargin: 12
                            spacing: 12

                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 32
                                height: 32
                                radius: 9
                                readonly property bool hasArcadeTile: !modelData.isCommand && Boolean(shellRoot.resolveArcadeIcon(modelData.desktopFile || "", modelData.name || ""))
                                color: modelData.isCommand
                                    ? shellRoot.themeAccentSoft
                                    : (hasArcadeTile ? "transparent" : (shellRoot.isDarkTheme ? "#121216" : "#FFFFFF"))
                                border.width: (!modelData.isCommand && !hasArcadeTile) ? 1 : 0
                                border.color: shellRoot.isDarkTheme ? "#28FFFFFF" : "#18000000"

                                Image {
                                    id: spotImg
                                    anchors.centerIn: parent
                                    width: 24
                                    height: 24
                                    source: {
                                        if (modelData.isCommand) return "";
                                        const arcade = shellRoot.resolveArcadeIcon(modelData.desktopFile || "", modelData.name || "");
                                        const chosen = arcade || modelData.iconPath || "";
                                        return chosen ? ("file://" + shellRoot.themedIconPath(chosen)) : "";
                                    }
                                    fillMode: Image.PreserveAspectFit
                                    smooth: true
                                    visible: status === Image.Ready
                                }

                                VectorIcon {
                                    anchors.centerIn: parent
                                    iconSize: 17
                                    strokeColor: modelData.isCommand ? shellRoot.themeAccent : shellRoot.themeTextPrimary
                                    svgPath: modelData.isCommand ? modelData.svg : shellRoot.fallbackSvgForApp(modelData.desktopFile || "", modelData.name)
                                    visible: modelData.isCommand || spotImg.status !== Image.Ready
                                }
                            }

                            Column {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - 48
                                spacing: 1

                                Text {
                                    width: parent.width
                                    elide: Text.ElideRight
                                    text: modelData.name
                                    color: shellRoot.themeTextPrimary
                                    font.family: shellRoot.uiFont
                                    font.pixelSize: 13
                                    font.weight: Font.SemiBold
                                }

                                Text {
                                    width: parent.width
                                    elide: Text.ElideRight
                                    visible: text.length > 0
                                    text: modelData.desc || ""
                                    color: shellRoot.themeTextMuted
                                    font.family: shellRoot.uiFont
                                    font.pixelSize: 11
                                }
                            }
                        }

                        MouseArea {
                            id: spotRowM
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: shellRoot.spotlightSelectedIndex = index
                            onClicked: shellRoot.executeLauncherItem(modelData)
                        }
                    }
                }
            }

            Text {
                anchors.centerIn: spotlightList
                visible: !shellRoot.isWallpaperMode && !shellRoot.isThemeMode && shellRoot.spotlightResults.length === 0
                text: "No matching apps or system options"
                color: shellRoot.themeTextMuted
                font.family: shellRoot.uiFont
                font.pixelSize: 12
            }

            // Bottom Pill Search Input (Spotlight)
            Rectangle {
                id: spotlightSearchPill
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.margins: 14
                anchors.bottomMargin: 12
                height: 42
                radius: 21
                color: shellRoot.themePillBg
                border.width: 1
                border.color: spotlightInput.activeFocus ? shellRoot.themeAccent : shellRoot.themeRim

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 12
                    spacing: 10

                    VectorIcon {
                        Layout.alignment: Qt.AlignVCenter
                        iconSize: 15
                        strokeColor: shellRoot.themeTextMuted
                        svgPath: "M11 3 A8 8 0 1 0 11 19 A8 8 0 1 0 11 3 M21 21 L16.65 16.65"
                    }

                    TextInput {
                        id: spotlightInput
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignVCenter
                        color: shellRoot.themeTextPrimary
                        font.family: shellRoot.uiFont
                        font.pixelSize: 13
                        selectionColor: shellRoot.themeAccentSoft
                        text: shellRoot.spotlightQuery
                        onTextChanged: {
                            shellRoot.spotlightQuery = text;
                            shellRoot.spotlightSelectedIndex = 0;
                            if (shellRoot.isWallpaperMode) {
                                shellRoot.wallpaperSelectedIndex = 0;
                                for (let i = 0; i < shellRoot.wallpapers.length; i++) {
                                    if (shellRoot.wallpapers[i].path === shellRoot.activeWallpaper) {
                                        shellRoot.wallpaperSelectedIndex = i;
                                        break;
                                    }
                                }
                            }
                        }

                        Keys.onLeftPressed: event => {
                            if (shellRoot.isWallpaperMode) {
                                const total = shellRoot.wallpapers.length + 1;
                                shellRoot.wallpaperSelectedIndex = Math.max(0, Math.min(total - 1, shellRoot.wallpaperSelectedIndex - 1));
                                wallpaperCarousel.positionViewAtIndex(shellRoot.wallpaperSelectedIndex, ListView.Contain);
                                event.accepted = true;
                            }
                        }
                        Keys.onRightPressed: event => {
                            if (shellRoot.isWallpaperMode) {
                                const total = shellRoot.wallpapers.length + 1;
                                shellRoot.wallpaperSelectedIndex = Math.max(0, Math.min(total - 1, shellRoot.wallpaperSelectedIndex + 1));
                                wallpaperCarousel.positionViewAtIndex(shellRoot.wallpaperSelectedIndex, ListView.Contain);
                                event.accepted = true;
                            }
                        }
                        Keys.onUpPressed: {
                            if (!shellRoot.isWallpaperMode && shellRoot.spotlightResults.length > 0)
                                shellRoot.spotlightSelectedIndex = Math.max(0, shellRoot.spotlightSelectedIndex - 1);
                        }
                        Keys.onDownPressed: {
                            if (!shellRoot.isWallpaperMode && shellRoot.spotlightResults.length > 0)
                                shellRoot.spotlightSelectedIndex = Math.min(shellRoot.spotlightResults.length - 1, shellRoot.spotlightSelectedIndex + 1);
                        }
                        Keys.onTabPressed: event => {
                            if (!shellRoot.isWallpaperMode && !shellRoot.isThemeMode && shellRoot.spotlightResults.length > 0) {
                                shellRoot.spotlightSelectedIndex = (shellRoot.spotlightSelectedIndex + 1) % shellRoot.spotlightResults.length;
                                event.accepted = true;
                            }
                        }
                        Keys.onBacktabPressed: event => {
                            if (!shellRoot.isWallpaperMode && !shellRoot.isThemeMode && shellRoot.spotlightResults.length > 0) {
                                shellRoot.spotlightSelectedIndex = (shellRoot.spotlightSelectedIndex - 1 + shellRoot.spotlightResults.length) % shellRoot.spotlightResults.length;
                                event.accepted = true;
                            }
                        }
                        Keys.onReturnPressed: {
                            if (shellRoot.isWallpaperMode) {
                                if (shellRoot.wallpaperSelectedIndex === shellRoot.wallpapers.length) {
                                    if (!addWallpaperProc.running)
                                        addWallpaperProc.running = true;
                                } else if (shellRoot.wallpaperSelectedIndex >= 0 && shellRoot.wallpaperSelectedIndex < shellRoot.wallpapers.length) {
                                    shellRoot.setWallpaper(shellRoot.wallpapers[shellRoot.wallpaperSelectedIndex].path);
                                }
                            } else if (shellRoot.spotlightResults.length > 0) {
                                const idx = Math.max(0, Math.min(shellRoot.spotlightResults.length - 1, shellRoot.spotlightSelectedIndex));
                                shellRoot.executeLauncherItem(shellRoot.spotlightResults[idx]);
                            }
                        }
                        Keys.onEscapePressed: shellRoot.spotlightOpen = false

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Search apps & system options..."
                            color: shellRoot.themeTextMuted
                            font.family: shellRoot.uiFont
                            font.pixelSize: 13
                            visible: parent.text.length === 0
                        }
                    }

                    // Clear search button
                    Item {
                        visible: shellRoot.spotlightQuery.length > 0
                        Layout.preferredWidth: 22
                        Layout.preferredHeight: 22
                        Layout.alignment: Qt.AlignVCenter

                        VectorIcon {
                            anchors.centerIn: parent
                            iconSize: 12
                            strokeColor: shellRoot.themeTextMuted
                            svgPath: "M18 6 L6 18 M6 6 L18 18"
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                shellRoot.spotlightQuery = "";
                                spotlightInput.forceActiveFocus();
                            }
                        }
                    }
                }
            }
        }
    }
}
