import QtQuick
import "../components"

// Caelestia-Style Horizontal Wallpaper Carousel + '+' Add Wallpaper Button
ListView {
    id: wallpaperCarousel
    required property var shellRoot
    required property var addWallpaperProc

    orientation: ListView.Horizontal
    spacing: 10
    clip: true
    model: shellRoot.wallpapers.concat([{ isAddButton: true, name: "Add Wallpaper", path: "" }])

    delegate: Item {
        required property var modelData
        required property int index
        readonly property bool isActiveWp: !modelData.isAddButton && modelData.path === shellRoot.activeWallpaper
        readonly property bool isSelectedWp: index === shellRoot.wallpaperSelectedIndex || wpMouse.containsMouse
        width: modelData.isAddButton ? 132 : 176
        height: wallpaperCarousel.height

        Item {
            anchors.fill: parent
            anchors.margins: 5
            scale: isSelectedWp ? 1.03 : 1.0
            Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

            Rectangle {
                anchors.fill: parent
                radius: 14
                color: modelData.isAddButton
                    ? (isSelectedWp ? shellRoot.themeAccentSoft : shellRoot.themePillBg)
                    : shellRoot.themePillBg
            }

            Image {
                anchors.fill: parent
                anchors.margins: 4
                source: modelData.isAddButton ? "" : ("file://" + modelData.path)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                visible: !modelData.isAddButton
            }

            // Bottom label bar inset cleanly inside image frame
            Rectangle {
                visible: !modelData.isAddButton
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: 4
                height: 26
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

            // '+' Add Own Wallpaper Button
            Column {
                visible: Boolean(modelData.isAddButton)
                anchors.centerIn: parent
                spacing: 8

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 40
                    height: 40
                    radius: 20
                    color: shellRoot.themeAccentSoft
                    border.width: 1
                    border.color: shellRoot.themeAccent

                    VectorIcon {
                        anchors.centerIn: parent
                        iconSize: 18
                        strokeColor: shellRoot.themeAccent
                        svgPath: "M12 5 L12 19 M5 12 L19 12"
                    }
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "Add Wallpaper"
                    color: shellRoot.themeTextPrimary
                    font.family: shellRoot.uiFont
                    font.pixelSize: 11
                    font.weight: Font.SemiBold
                }
            }

            // Selection & Active Border Overlay (drawn above image so rounded corners stay crisp)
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
                    } else {
                        shellRoot.setWallpaper(modelData.path);
                    }
                }
            }
        }
    }
}
