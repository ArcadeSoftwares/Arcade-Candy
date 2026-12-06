import QtQuick
import Quickshell
import Quickshell.Wayland
import "../components"

// Centered 30-Second Power Confirmation Modal (Shut Down, Restart, Log Out)
PanelWindow {
    required property var shellRoot
    required property var targetScreen
    required property bool isPrimary
    visible: isPrimary && confirmBackdrop.opacity > 0.01
    screen: targetScreen
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: shellRoot.powerConfirmOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }

    readonly property bool isPoweroff: shellRoot.pendingPowerAction === "poweroff"
    readonly property bool isReboot: shellRoot.pendingPowerAction === "reboot"
    readonly property string actionTitle: isPoweroff ? "Shut Down Computer?" : (isReboot ? "Restart Computer?" : "Log Out of Session?")
    readonly property string verbLabel: isPoweroff ? "Shut Down" : (isReboot ? "Restart" : "Log Out")
    readonly property string verbDesc: isPoweroff ? "shut down" : (isReboot ? "restart" : "log out")
    readonly property string iconSvg: isPoweroff
        ? "M18.36 6.64 A9 9 0 1 1 5.64 6.64 M12 2 L12 12"
        : (isReboot ? "M23 4 L23 10 L17 10 M20.49 15 A9 9 0 1 1 18.37 5.64 L23 10" : "M9 21 L5 21 A2 2 0 0 1 3 19 L3 5 A2 2 0 0 1 5 3 L9 3 M16 17 L21 12 L16 7 M21 12 L9 12")

    Rectangle {
        id: confirmBackdrop
        anchors.fill: parent
        color: "#8A000000"
        opacity: shellRoot.powerConfirmOpen ? 1.0 : 0.0
        Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.InOutCubic } }

        focus: shellRoot.powerConfirmOpen
        Keys.onEscapePressed: shellRoot.cancelPowerAction()

        MouseArea {
            anchors.fill: parent
            onClicked: shellRoot.cancelPowerAction()
        }

        Rectangle {
            anchors.centerIn: parent
            width: 340
            height: pwrConfCol.implicitHeight + 36
            radius: 26
            color: shellRoot.themeSurface
            border.width: 1
            border.color: shellRoot.themeRim
            scale: shellRoot.powerConfirmOpen ? 1.0 : 0.90
            Behavior on scale { NumberAnimation { duration: 210; easing.type: Easing.OutBack } }

            MouseArea {
                anchors.fill: parent
                onPressed: mouse => mouse.accepted = true
            }

            Column {
                id: pwrConfCol
                anchors.fill: parent
                anchors.margins: 18
                spacing: 12

                // Icon badge
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 46
                    height: 46
                    radius: 23
                    color: isPoweroff ? "#26EF4444" : shellRoot.themeAccentSoft
                    border.width: 1
                    border.color: isPoweroff ? "#66EF4444" : shellRoot.themeAccent

                    VectorIcon {
                        anchors.centerIn: parent
                        iconSize: 20
                        strokeColor: isPoweroff ? "#FCA5A5" : shellRoot.themeAccent
                        svgPath: iconSvg
                    }
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: actionTitle
                    color: shellRoot.themeTextPrimary
                    font.family: shellRoot.uiFont
                    font.pixelSize: 15
                    font.weight: Font.Bold
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    text: "System will " + verbDesc + " automatically in " + shellRoot.powerCountdown + "s."
                    color: shellRoot.themeTextMuted
                    font.family: shellRoot.uiFont
                    font.pixelSize: 12
                }

                // 30-second progress bar
                Rectangle {
                    width: parent.width
                    height: 4
                    radius: 2
                    color: shellRoot.themePillBg

                    Rectangle {
                        height: parent.height
                        radius: 2
                        width: parent.width * Math.max(0, Math.min(1, shellRoot.powerCountdown / 30.0))
                        color: isPoweroff ? "#EF4444" : shellRoot.themeAccent
                        Behavior on width { NumberAnimation { duration: 950; easing.type: Easing.Linear } }
                    }
                }

                // Cancel / Confirm Now Buttons
                Row {
                    width: parent.width
                    spacing: 10

                    Rectangle {
                        width: (parent.width - 10) / 2
                        height: 38
                        radius: 19
                        color: cnlM.containsMouse ? shellRoot.themePillHover : shellRoot.themePillBg
                        border.width: 1
                        border.color: shellRoot.themeRim

                        Text {
                            anchors.centerIn: parent
                            text: "Cancel"
                            color: shellRoot.themeTextPrimary
                            font.family: shellRoot.uiFont
                            font.pixelSize: 12
                            font.weight: Font.SemiBold
                        }

                        MouseArea {
                            id: cnlM
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: shellRoot.cancelPowerAction()
                        }
                    }

                    Rectangle {
                        width: (parent.width - 10) / 2
                        height: 38
                        radius: 19
                        color: okM.containsMouse
                            ? (isPoweroff ? "#DC2626" : shellRoot.themeAccent)
                            : (isPoweroff ? "#EF4444" : shellRoot.themeAccent)

                        Text {
                            anchors.centerIn: parent
                            text: verbLabel + " Now"
                            color: "#FFFFFF"
                            font.family: shellRoot.uiFont
                            font.pixelSize: 12
                            font.weight: Font.Bold
                        }

                        MouseArea {
                            id: okM
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: shellRoot.executePowerActionNow()
                        }
                    }
                }
            }
        }
    }
}
