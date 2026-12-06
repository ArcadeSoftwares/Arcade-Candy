import QtQuick

// Theme & Custom Color Picker Drawer ('theme')
Column {
    required property var shellRoot
    spacing: 14

    // Row 1: Dynamic (Wallpaper) + Light + Dark pills
    Row {
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: 10

        Rectangle {
            height: 34; width: dynLbl.implicitWidth + 28; radius: 17
            color: shellRoot.dynamicTheme ? shellRoot.themeAccentSoft : shellRoot.themePillBg
            border.width: 1; border.color: shellRoot.dynamicTheme ? shellRoot.themeAccent : shellRoot.themeRim
            Text {
                id: dynLbl; anchors.centerIn: parent
                text: "Dynamic (Wallpaper)"
                color: shellRoot.themeTextPrimary; font.family: shellRoot.uiFont; font.pixelSize: 12; font.weight: Font.SemiBold
            }
            MouseArea {
                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                onClicked: {
                    shellRoot.dynamicTheme = true;
                    shellRoot.updateAdaptiveTheme(shellRoot.activeWallpaper);
                }
            }
        }

        Rectangle {
            height: 34; width: 84; radius: 17
            color: !shellRoot.isDarkTheme ? shellRoot.themeAccentSoft : shellRoot.themePillBg
            border.width: 1; border.color: !shellRoot.isDarkTheme ? shellRoot.themeAccent : shellRoot.themeRim
            Text {
                anchors.centerIn: parent; text: "Light"
                color: shellRoot.themeTextPrimary; font.family: shellRoot.uiFont; font.pixelSize: 12; font.weight: Font.SemiBold
            }
            MouseArea {
                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                onClicked: shellRoot.setLightDarkMode(false)
            }
        }

        Rectangle {
            height: 34; width: 84; radius: 17
            color: shellRoot.isDarkTheme ? shellRoot.themeAccentSoft : shellRoot.themePillBg
            border.width: 1; border.color: shellRoot.isDarkTheme ? shellRoot.themeAccent : shellRoot.themeRim
            Text {
                anchors.centerIn: parent; text: "Dark"
                color: shellRoot.themeTextPrimary; font.family: shellRoot.uiFont; font.pixelSize: 12; font.weight: Font.SemiBold
            }
            MouseArea {
                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                onClicked: shellRoot.setLightDarkMode(true)
            }
        }
    }

    // Row 2: Curated Accent Color Swatches
    Row {
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: 14

        Repeater {
            model: [
                { hue: 38, hex: "#F59E0B" },
                { hue: 198, hex: "#38BDF8" },
                { hue: 270, hex: "#A855F7" },
                { hue: 330, hex: "#EC4899" },
                { hue: 156, hex: "#34D399" },
                { hue: 0, hex: "#F87171" },
                { hue: 215, hex: "#94A3B8" }
            ]
            delegate: Rectangle {
                required property var modelData
                readonly property bool isCurrent: !shellRoot.dynamicTheme && Math.abs(shellRoot.customHue - modelData.hue) < 8
                width: 30; height: 30; radius: 15
                color: modelData.hex
                border.width: isCurrent ? 3 : 1
                border.color: isCurrent ? "#FFFFFF" : shellRoot.themeRim
                scale: swatchM.containsMouse ? 1.15 : 1.0
                Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

                MouseArea {
                    id: swatchM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: shellRoot.setCustomAccentHue(modelData.hue)
                }
            }
        }
    }

    // Row 3: Continuous Full-Spectrum Custom Color Picker Slider
    Item {
        width: parent.width - 20
        height: 26
        anchors.horizontalCenter: parent.horizontalCenter

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width
            height: 14
            radius: 7
            border.width: 1
            border.color: shellRoot.themeRim
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.00; color: "#EF4444" }
                GradientStop { position: 0.17; color: "#F59E0B" }
                GradientStop { position: 0.33; color: "#22C55E" }
                GradientStop { position: 0.50; color: "#06B6D4" }
                GradientStop { position: 0.67; color: "#3B82F6" }
                GradientStop { position: 0.83; color: "#A855F7" }
                GradientStop { position: 1.00; color: "#EC4899" }
            }
        }

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: 22; height: 22; radius: 11
            x: Math.max(0, Math.min(parent.width - width, (shellRoot.customHue / 360.0) * (parent.width - width)))
            color: shellRoot.themeAccent
            border.width: 2.5
            border.color: "#FFFFFF"
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: mouse => shellRoot.setCustomAccentHue((mouse.x / width) * 360.0)
            onPositionChanged: mouse => {
                if (pressed)
                    shellRoot.setCustomAccentHue((mouse.x / width) * 360.0);
            }
        }
    }
}
