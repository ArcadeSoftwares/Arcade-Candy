import QtQuick
import Quickshell
import Quickshell.Wayland
import "../components"

// Floating Liquid Pill OSD for Volume, Brightness, and Caps Lock
PanelWindow {
    required property var shellRoot
    required property var targetScreen
    required property bool isPrimary
    visible: isPrimary && (osdCard.opacity > 0.01)
    screen: targetScreen
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    mask: Region {}
    anchors { bottom: true }
    margins.bottom: 108
    implicitWidth: 272
    implicitHeight: 62

    Item {
        id: osdCard
        anchors.fill: parent
        property bool _entered: false
        Component.onCompleted: Qt.callLater(function() { _entered = true; })
        readonly property bool isOpen: shellRoot.osdOpen && _entered

        opacity: isOpen ? 1.0 : 0.0
        scale: isOpen ? 1.0 : 0.90
        transform: Translate {
            y: osdCard.isOpen ? 0 : 12
            Behavior on y { NumberAnimation { duration: 240; easing.type: Easing.OutQuint } }
        }
        Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: 240; easing.type: Easing.OutQuint } }

        readonly property bool isCaps: shellRoot.osdType === "capslock"
        readonly property bool isBri: shellRoot.osdType === "brightness"
        readonly property bool isMuted: !isBri && !isCaps && shellRoot.osdMuted
        readonly property string iconSvg: isCaps
            ? "M12 4 L5 12 L9 12 L9 18 L15 18 L15 12 L19 12 Z M6 20 L18 20"
            : (isBri
                ? "M12 7 A5 5 0 1 0 12 17 A5 5 0 1 0 12 7 Z M12 1 L12 3 M12 21 L12 23 M4.22 4.22 L5.64 5.64 M18.36 18.36 L19.78 19.78 M1 12 L3 12 M21 12 L23 12 M4.22 19.78 L5.64 18.36 M18.36 5.64 L19.78 4.22"
                : (isMuted
                    ? "M11 5 L6 9 L2 9 L2 15 L6 15 L11 19 Z M23 9 L17 15 M17 9 L23 15"
                    : "M11 5 L6 9 L2 9 L2 15 L6 15 L11 19 Z M15.54 8.46 A5 5 0 0 1 15.54 15.54 M19.07 4.93 A10 10 0 0 1 19.07 19.07"))
        readonly property string titleText: isCaps
            ? (shellRoot.osdValue > 0 ? "Caps Lock On" : "Caps Lock Off")
            : (isBri ? "Brightness" : (isMuted ? "Muted" : "Volume"))

        Rectangle {
            anchors.centerIn: parent
            width: 256
            height: 50
            radius: 25
            color: shellRoot.themeSurfaceSolid
            border.width: 1
            border.color: shellRoot.themeRim

            Row {
                anchors.fill: parent
                anchors.leftMargin: 16
                anchors.rightMargin: 16
                spacing: 12

                VectorIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    iconSize: 18
                    strokeColor: osdCard.isMuted ? shellRoot.themeTextMuted : shellRoot.themeAccent
                    iconName: osdCard.isCaps ? "capslock" : (osdCard.isBri ? "brightness" : (osdCard.isMuted ? "volume-mute" : "volume"))
                    svgPath: osdCard.iconSvg
                }

                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    width: osdCard.isCaps ? 180 : 142
                    spacing: 5

                    Text {
                        text: osdCard.titleText
                        color: shellRoot.themeTextPrimary
                        font.family: shellRoot.uiFont
                        font.pixelSize: 12
                        font.weight: Font.SemiBold
                    }

                    Rectangle {
                        visible: !osdCard.isCaps
                        width: parent.width
                        height: 5
                        radius: 2.5
                        color: shellRoot.themePillBg

                        Rectangle {
                            height: parent.height
                            radius: 2.5
                            width: osdCard.isMuted ? 0 : (parent.width * Math.max(0, Math.min(1, shellRoot.osdValue / 100.0)))
                            color: shellRoot.themeAccent
                            Behavior on width { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                        }
                    }
                }

                Text {
                    visible: !osdCard.isCaps
                    anchors.verticalCenter: parent.verticalCenter
                    width: 34
                    horizontalAlignment: Text.AlignRight
                    text: osdCard.isMuted ? "0%" : (shellRoot.osdValue + "%")
                    color: shellRoot.themeTextMuted
                    font.family: shellRoot.uiFont
                    font.pixelSize: 11
                    font.weight: Font.Bold
                }
            }
        }
    }
}
