import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../components"

// 12. Centered iOS-Style Trash Confirmation Modal
PanelWindow {
    required property var shellRoot
    required property var targetScreen
    required property bool isPrimary
    visible: isPrimary && shellRoot.confirmModalOpen
    screen: targetScreen
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }

    Rectangle {
        anchors.fill: parent
        color: "#88000000"

        MouseArea {
            anchors.fill: parent
            onClicked: shellRoot.confirmModalOpen = false
        }

        Rectangle {
            anchors.centerIn: parent
            width: 320
            height: confirmCol.implicitHeight + 36
            radius: 28
            color: shellRoot.themeSurface
            border.width: 1
            border.color: shellRoot.themeRim
            antialiasing: true
            scale: shellRoot.confirmModalOpen ? 1.0 : 0.92
            Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }

            MouseArea {
                anchors.fill: parent
                onPressed: mouse => mouse.accepted = true
            }

            Column {
                id: confirmCol
                anchors.fill: parent
                anchors.margins: 18
                spacing: 10

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 42
                    height: 42
                    radius: 21
                    color: "#26FB7185"
                    border.width: 1
                    border.color: "#55FB7185"

                    VectorIcon {
                        anchors.centerIn: parent
                        iconSize: 20
                        strokeColor: "#FB7185"
                        svgPath: "M3 6 L21 6 M8 6 L8 4 L16 4 L16 6 M19 6 L18 20 L6 20 L5 6"
                    }
                }

                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    text: shellRoot.confirmModalTitle
                    color: shellRoot.themeTextPrimary
                    font.family: shellRoot.uiFont
                    font.pixelSize: 15
                    font.weight: Font.Bold
                }

                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    text: shellRoot.confirmModalMessage
                    color: shellRoot.themeTextMuted
                    font.family: shellRoot.uiFont
                    font.pixelSize: 12
                }

                Item { width: 1; height: 4 }

                Row {
                    width: parent.width
                    spacing: 10

                    Rectangle {
                        width: (parent.width - 10) / 2
                        height: 38
                        radius: 19
                        color: cCancelM.containsMouse ? shellRoot.themePillHover : shellRoot.themePillBg

                        Text {
                            anchors.centerIn: parent
                            text: "Cancel"
                            color: shellRoot.themeTextPrimary
                            font.family: shellRoot.uiFont
                            font.pixelSize: 13
                            font.weight: Font.SemiBold
                        }

                        MouseArea {
                            id: cCancelM
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: shellRoot.confirmModalOpen = false
                        }
                    }

                    Rectangle {
                        width: (parent.width - 10) / 2
                        height: 38
                        radius: 19
                        color: cTrashM.containsMouse ? "#E11D48" : "#44FB7185"

                        Text {
                            anchors.centerIn: parent
                            text: "Move to Trash"
                            color: cTrashM.containsMouse ? "#FFFFFF" : "#FB7185"
                            font.family: shellRoot.uiFont
                            font.pixelSize: 13
                            font.weight: Font.SemiBold
                        }

                        MouseArea {
                            id: cTrashM
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                const targets = (shellRoot.confirmModalTargets && shellRoot.confirmModalTargets.length > 0)
                                    ? shellRoot.confirmModalTargets
                                    : (shellRoot.confirmModalTargetPath ? [shellRoot.confirmModalTargetPath] : []);
                                shellRoot.confirmModalOpen = false;
                                if (targets.length === 0) return;
                                for (let i = 0; i < targets.length; i++) {
                                    const esc = targets[i].replace(/'/g, "'\\''");
                                    Quickshell.execDetached(["sh", "-c", "gio trash '" + esc + "' 2>/dev/null || (mkdir -p \"$HOME/.local/share/Trash/files\" && mv '" + esc + "' \"$HOME/.local/share/Trash/files/\")"]);
                                }
                                shellRoot.selectedDesktopPaths = [];
                                shellRoot.selectedDesktopPath = "";
                                shellRoot.refreshDesktopDelayed();
                            }
                        }
                    }
                }
            }
        }
    }
}
