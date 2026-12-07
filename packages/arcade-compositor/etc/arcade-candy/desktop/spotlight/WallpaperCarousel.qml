import QtQuick
import "../components"

// Horizontal Wallpaper Carousel with Desktop / Lockscreen Target Switcher + Custom Picker
Item {
    id: wpRoot
    required property var shellRoot
    required property var addWallpaperProc

    readonly property bool isLockTarget: shellRoot.wallpaperTarget === "lockscreen"
    readonly property var carouselItems: {
        const prefix = isLockTarget
            ? [{ isUnsplashDefault: true, name: "Unsplash Default", path: "unsplash" }]
            : [{ isThemeDefault: true, name: "Theme Auto", path: "" }];
        return prefix.concat(shellRoot.wallpapers).concat([{ isAddButton: true, name: "Add Wallpaper", path: "" }]);
    }

    function positionViewAtIndex(idx, mode) {
        carouselList.positionViewAtIndex(idx, mode);
    }

    function activateSelected() {
        const items = wpRoot.carouselItems;
        if (shellRoot.wallpaperSelectedIndex < 0 || shellRoot.wallpaperSelectedIndex >= items.length)
            return;
        const item = items[shellRoot.wallpaperSelectedIndex];
        if (item.isAddButton) {
            if (!addWallpaperProc.running)
                addWallpaperProc.running = true;
        } else if (item.isUnsplashDefault) {
            shellRoot.setLockWallpaper("unsplash");
        } else if (item.isThemeDefault) {
            shellRoot.resetDesktopWallpaper();
        } else if (wpRoot.isLockTarget) {
            shellRoot.setLockWallpaper(item.path);
        } else {
            shellRoot.setWallpaper(item.path);
        }
    }

    // Target Switcher Row (Desktop | Lockscreen | + Add Custom)
    Row {
        id: targetTabs
        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: 8

        Repeater {
            model: [
                { id: "desktop", label: "Desktop Wallpaper" },
                { id: "lockscreen", label: "Lockscreen Wallpaper" }
            ]
            delegate: Rectangle {
                required property var modelData
                readonly property bool active: shellRoot.wallpaperTarget === modelData.id
                height: 28
                width: tabLbl.implicitWidth + 24
                radius: 14
                color: active ? shellRoot.themeAccentSoft : (tabM.containsMouse ? shellRoot.themePillHover : shellRoot.themePillBg)
                border.width: 1
                border.color: active ? shellRoot.themeAccent : shellRoot.themeRim

                Text {
                    id: tabLbl
                    anchors.centerIn: parent
                    text: modelData.label
                    color: active ? shellRoot.themeTextPrimary : shellRoot.themeTextMuted
                    font.family: shellRoot.uiFont
                    font.pixelSize: 11
                    font.weight: active ? Font.SemiBold : Font.Medium
                }

                MouseArea {
                    id: tabM
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: shellRoot.wallpaperTarget = modelData.id
                }
            }
        }

        // Always-visible '+ Add Wallpaper' button
        Rectangle {
            height: 28
            width: addBtnRow.implicitWidth + 20
            radius: 14
            color: addTopM.containsMouse ? shellRoot.themeAccentSoft : shellRoot.themePillBg
            border.width: 1
            border.color: addTopM.containsMouse ? shellRoot.themeAccent : shellRoot.themeRim

            Row {
                id: addBtnRow
                anchors.centerIn: parent
                spacing: 6

                VectorIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    iconSize: 12
                    strokeColor: shellRoot.themeAccent
                    svgPath: "M12 5 L12 19 M5 12 L19 12"
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Add Wallpaper"
                    color: shellRoot.themeTextPrimary
                    font.family: shellRoot.uiFont
                    font.pixelSize: 11
                    font.weight: Font.SemiBold
                }
            }

            MouseArea {
                id: addTopM
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (!addWallpaperProc.running)
                        addWallpaperProc.running = true;
                }
            }
        }
    }

    ListView {
        id: carouselList
        anchors.top: targetTabs.bottom
        anchors.topMargin: 8
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        orientation: ListView.Horizontal
        spacing: 10
        clip: true
        model: wpRoot.carouselItems

        delegate: Item {
            required property var modelData
            required property int index
            readonly property bool isSpecialCard: Boolean(modelData.isAddButton) || Boolean(modelData.isUnsplashDefault) || Boolean(modelData.isThemeDefault)
            readonly property bool isActiveWp: wpRoot.isLockTarget
                ? (modelData.isUnsplashDefault ? shellRoot.activeLockWallpaper === "unsplash" : (!modelData.isAddButton && modelData.path === shellRoot.activeLockWallpaper))
                : (modelData.isThemeDefault ? !shellRoot.hasCustomWallpaper : (!modelData.isAddButton && shellRoot.hasCustomWallpaper && modelData.path === shellRoot.activeWallpaper))
            readonly property bool isSelectedWp: index === shellRoot.wallpaperSelectedIndex || wpMouse.containsMouse
            width: modelData.isAddButton ? 132 : 168
            height: carouselList.height

            Item {
                anchors.fill: parent
                anchors.margins: 4
                scale: isSelectedWp ? 1.03 : 1.0
                Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

                Rectangle {
                    anchors.fill: parent
                    radius: 14
                    color: isSpecialCard
                        ? (isActiveWp || isSelectedWp ? shellRoot.themeAccentSoft : shellRoot.themePillBg)
                        : shellRoot.themePillBg
                }

                Image {
                    anchors.fill: parent
                    anchors.margins: 4
                    source: isSpecialCard ? "" : ("file://" + modelData.path)
                    sourceSize.width: 320
                    sourceSize.height: 180
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    visible: !isSpecialCard
                }

                // Bottom label bar inset cleanly inside image frame
                Rectangle {
                    visible: !isSpecialCard
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.margins: 4
                    height: 24
                    color: "#BA100C10"

                    Text {
                        anchors.centerIn: parent
                        width: parent.width - 12
                        elide: Text.ElideRight
                        horizontalAlignment: Text.AlignHCenter
                        text: modelData.name
                        color: "#F8FAFC"
                        font.family: shellRoot.uiFont
                        font.pixelSize: 11
                        font.weight: isActiveWp ? Font.Bold : Font.Medium
                    }
                }

                // Special Card Content (Theme Auto / Unsplash Default / Add Wallpaper)
                Column {
                    visible: isSpecialCard
                    anchors.centerIn: parent
                    spacing: 6

                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 36
                        height: 36
                        radius: 18
                        color: shellRoot.themeAccentSoft
                        border.width: 1
                        border.color: shellRoot.themeAccent

                        VectorIcon {
                            anchors.centerIn: parent
                            iconSize: 17
                            strokeColor: shellRoot.themeAccent
                            svgPath: modelData.isAddButton
                                ? "M12 5 L12 19 M5 12 L19 12"
                                : (modelData.isUnsplashDefault
                                    ? "M12 2 A10 10 0 1 0 12 22 A10 10 0 1 0 12 2 M2 12 L22 12 M12 2 A15 15 0 0 1 12 22 M12 2 A15 15 0 0 0 12 22"
                                    : "M12 3 A9 9 0 1 0 12 21 A9 9 0 1 0 12 3 M12 7 L12 12 L15 15")
                        }
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: modelData.name
                        color: shellRoot.themeTextPrimary
                        font.family: shellRoot.uiFont
                        font.pixelSize: 11
                        font.weight: Font.SemiBold
                    }
                }

                // Selection & Active Border Overlay
                Rectangle {
                    anchors.fill: parent
                    radius: 14
                    color: "transparent"
                    border.width: isActiveWp ? 2.5 : (isSelectedWp ? 2 : 1)
                    border.color: isActiveWp ? shellRoot.themeAccent : (isSelectedWp ? shellRoot.themeTextPrimary : shellRoot.themeRim)
                }

                MouseArea {
                    id: wpMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onEntered: shellRoot.wallpaperSelectedIndex = index
                    onClicked: {
                        shellRoot.wallpaperSelectedIndex = index;
                        if (modelData.isAddButton) {
                            if (!addWallpaperProc.running)
                                addWallpaperProc.running = true;
                        } else if (modelData.isUnsplashDefault) {
                            shellRoot.setLockWallpaper("unsplash");
                        } else if (modelData.isThemeDefault) {
                            shellRoot.resetDesktopWallpaper();
                        } else if (wpRoot.isLockTarget) {
                            shellRoot.setLockWallpaper(modelData.path);
                        } else {
                            shellRoot.setWallpaper(modelData.path);
                        }
                    }
                }
            }
        }
    }
}
