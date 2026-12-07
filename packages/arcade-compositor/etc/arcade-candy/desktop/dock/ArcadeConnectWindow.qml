import QtQuick
import Quickshell
import Quickshell.Wayland
import "../components"

// Dummy Arcade Connect Application Window (theme-aware, lazy-loaded)
PanelWindow {
    required property var shellRoot
    required property var targetScreen
    required property bool isPrimary
    visible: isPrimary && (connectCard.opacity > 0.01)
    screen: targetScreen
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: shellRoot.arcadeConnectScreenOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }

    Item {
        id: connectCard
        anchors.fill: parent
        property bool _entered: false
        Component.onCompleted: Qt.callLater(function() { _entered = true; })
        readonly property bool isOpen: shellRoot.arcadeConnectScreenOpen && _entered

        opacity: isOpen ? 1.0 : 0.0
        Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

        focus: shellRoot.arcadeConnectScreenOpen
        Keys.onEscapePressed: shellRoot.arcadeConnectScreenOpen = false

        // Subtle backdrop
        Rectangle {
            anchors.fill: parent
            color: "#55000000"
            MouseArea {
                anchors.fill: parent
                onClicked: shellRoot.arcadeConnectScreenOpen = false
            }
        }

        Rectangle {
            anchors.centerIn: parent
            width: 640
            height: 440
            radius: 24
            color: shellRoot.themeSurfaceSolid
            border.width: 1
            border.color: shellRoot.themeRim
            scale: connectCard.isOpen ? 1.0 : 0.94
            Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutQuint } }

            MouseArea {
                anchors.fill: parent
                onPressed: mouse => mouse.accepted = true
            }

            Column {
                anchors.fill: parent
                anchors.margins: 20
                spacing: 18

                // Header Bar
                Item {
                    width: parent.width
                    height: 40

                    Row {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 10

                        Image {
                            width: 28
                            height: 28
                            anchors.verticalCenter: parent.verticalCenter
                            source: "file://" + shellRoot.themedIconPath("/usr/share/icons/ArcadeCandy/dark/Connect.png")
                            sourceSize.width: 56
                            sourceSize.height: 56
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Arcade Connect"
                            color: shellRoot.themeTextPrimary
                            font.family: shellRoot.uiFont
                            font.pixelSize: 16
                            font.weight: Font.Bold
                        }

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            height: 22
                            width: statusLbl.implicitWidth + 16
                            radius: 11
                            color: shellRoot.arcadeConnectEnabled ? shellRoot.themeAccentSoft : shellRoot.themePillBg
                            border.width: 1
                            border.color: shellRoot.arcadeConnectEnabled ? shellRoot.themeAccent : shellRoot.themeRim

                            Text {
                                id: statusLbl
                                anchors.centerIn: parent
                                text: shellRoot.arcadeConnectEnabled ? "On · Ready" : "Off"
                                color: shellRoot.arcadeConnectEnabled ? shellRoot.themeAccent : shellRoot.themeTextMuted
                                font.family: shellRoot.uiFont
                                font.pixelSize: 10
                                font.weight: Font.SemiBold
                            }
                        }
                    }

                    Rectangle {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: 30
                        height: 30
                        radius: 15
                        color: closeM.containsMouse ? shellRoot.themePillHover : shellRoot.themePillBg
                        VectorIcon {
                            anchors.centerIn: parent
                            iconSize: 13
                            strokeColor: shellRoot.themeTextPrimary
                            iconName: "close"
                        }
                        MouseArea {
                            id: closeM
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: shellRoot.arcadeConnectScreenOpen = false
                        }
                    }
                }

                Rectangle { width: parent.width; height: 1; color: shellRoot.themeRim }

                // Center Hero Card
                Item {
                    width: parent.width
                    height: 280

                    Column {
                        anchors.centerIn: parent
                        width: 440
                        spacing: 14

                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 68
                            height: 68
                            radius: 34
                            color: shellRoot.themeAccentSoft
                            border.width: 1
                            border.color: shellRoot.themeAccent

                            VectorIcon {
                                anchors.centerIn: parent
                                iconSize: 30
                                strokeColor: shellRoot.themeAccent
                                iconName: "pair"
                            }
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "Pair Nearby Devices"
                            color: shellRoot.themeTextPrimary
                            font.family: shellRoot.uiFont
                            font.pixelSize: 18
                            font.weight: Font.Bold
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            wrapMode: Text.WordWrap
                            text: "Connect your phone or another PC to share files, sync clipboard, and mirror notifications across Arcade OS."
                            color: shellRoot.themeTextMuted
                            font.family: shellRoot.uiFont
                            font.pixelSize: 12
                        }

                        Row {
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: 10
                            topPadding: 6

                            Rectangle {
                                height: 36
                                width: toggleTxt.implicitWidth + 32
                                radius: 18
                                color: shellRoot.arcadeConnectEnabled ? shellRoot.themePillBg : shellRoot.themeAccent
                                border.width: 1
                                border.color: shellRoot.arcadeConnectEnabled ? shellRoot.themeRim : shellRoot.themeAccent

                                Text {
                                    id: toggleTxt
                                    anchors.centerIn: parent
                                    text: shellRoot.arcadeConnectEnabled ? "Turn Off Connect" : "Turn On Connect"
                                    color: shellRoot.arcadeConnectEnabled ? shellRoot.themeTextPrimary : "#FFFFFF"
                                    font.family: shellRoot.uiFont
                                    font.pixelSize: 12
                                    font.weight: Font.SemiBold
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: shellRoot.arcadeConnectEnabled = !shellRoot.arcadeConnectEnabled
                                }
                            }

                            Rectangle {
                                height: 36
                                width: filesTxt.implicitWidth + 32
                                radius: 18
                                color: filesM.containsMouse ? shellRoot.themePillHover : shellRoot.themePillBg
                                border.width: 1
                                border.color: shellRoot.themeRim

                                Text {
                                    id: filesTxt
                                    anchors.centerIn: parent
                                    text: "Transfer Files"
                                    color: shellRoot.themeTextPrimary
                                    font.family: shellRoot.uiFont
                                    font.pixelSize: 12
                                    font.weight: Font.SemiBold
                                }

                                MouseArea {
                                    id: filesM
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: Quickshell.execDetached(["nautilus"])
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
