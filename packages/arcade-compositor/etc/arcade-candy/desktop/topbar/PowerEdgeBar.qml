import QtQuick
import Quickshell
import Quickshell.Wayland
import "../components"

// 5b. Right-Edge Liquid Power Bar (slides from right screen border)
PanelWindow {
    required property var shellRoot
    required property var targetScreen
    required property bool isPrimary
    visible: isPrimary && powerCard.opacity > 0.01
    screen: targetScreen
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: shellRoot.powerMenuOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }

    Item {
        id: powerCard
        anchors.fill: parent
        property bool _entered: false
        Component.onCompleted: Qt.callLater(function() { _entered = true; })
        readonly property bool isOpen: shellRoot.powerMenuOpen && _entered
        opacity: isOpen ? 1.0 : 0.0
        Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

        focus: shellRoot.powerMenuOpen
        Keys.onEscapePressed: shellRoot.powerMenuOpen = false

        // Dismiss on outside click
        MouseArea {
            anchors.fill: parent
            onClicked: shellRoot.powerMenuOpen = false
        }

        Item {
            id: edgeSlideContainer
            anchors.top: parent.top
            anchors.topMargin: 42
            anchors.right: parent.right
            anchors.rightMargin: 8
            width: 88
            height: powerBody.height + 36
            transform: Translate {
                x: powerCard.isOpen ? 0 : 96
                Behavior on x { NumberAnimation { duration: 300; easing.type: Easing.OutQuint } }
            }

            // Top-right concave liquid fillet
            CornerFillet {
                fillColor: shellRoot.themeSurfaceSolid
                anchors.bottom: powerBody.top
                anchors.right: powerBody.right
                filletSize: 18
                rotation: 180
            }

            // Bottom-right concave liquid fillet
            CornerFillet {
                fillColor: shellRoot.themeSurfaceSolid
                anchors.top: powerBody.bottom
                anchors.right: powerBody.right
                filletSize: 18
                rotation: 90
            }

            Rectangle {
                id: powerBody
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: 68
                height: powerCol.implicitHeight + 24
                radius: 20
                color: shellRoot.themeSurfaceSolid

                // Flatten right edge to merge flush with 8px screen frame
                Rectangle {
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    anchors.right: parent.right
                    width: 20
                    color: shellRoot.themeSurfaceSolid
                }

                MouseArea {
                    anchors.fill: parent
                    onPressed: mouse => mouse.accepted = true
                }

                Column {
                    id: powerCol
                    anchors.centerIn: parent
                    width: 48
                    spacing: 10

                    Repeater {
                        model: {
                            const items = [
                                { label: "Shut Down", iconName: "power", svg: "M18.36 6.64 A9 9 0 1 1 5.64 6.64 M12 2 L12 12", action: "poweroff", danger: true },
                                { label: "Restart", iconName: "restart", svg: "M23 4 L23 10 L17 10 M20.49 15 A9 9 0 1 1 18.37 5.64 L23 10", action: "reboot", danger: false },
                                { label: "Lock Screen", iconName: "lock", svg: "M6 11 L18 11 L18 20 L6 20 Z M8 11 L8 7 A4 4 0 0 1 16 7 L16 11", action: "lock", danger: false },
                                { label: "Log Out", iconName: "logout", svg: "M9 21 L5 21 A2 2 0 0 1 3 19 L3 5 A2 2 0 0 1 5 3 L9 3 M16 17 L21 12 L16 7 M21 12 L9 12", action: "session", danger: false }
                            ];
                            if (shellRoot.isLiveBoot)
                                items.push({ label: "Install OS", iconName: "install", svg: "M12 3 L12 15 M7 10 L12 15 L17 10 M4 19 L20 19", action: "install", danger: false });
                            return items;
                        }

                        delegate: Rectangle {
                            required property var modelData
                            width: 48
                            height: 48
                            radius: 14
                            color: pwrTileM.containsMouse
                                ? (modelData.danger ? "#44EF4444" : shellRoot.themePillHover)
                                : (modelData.danger ? "#24EF4444" : shellRoot.themePillBg)
                            border.width: 1
                            border.color: pwrTileM.containsMouse
                                ? (modelData.danger ? "#88EF4444" : shellRoot.themeAccent)
                                : shellRoot.themeRim
                            scale: pwrTileM.pressed ? 0.92 : (pwrTileM.containsMouse ? 1.05 : 1.0)
                            Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                            Behavior on color { ColorAnimation { duration: 140 } }

                            VectorIcon {
                                anchors.centerIn: parent
                                iconSize: 20
                                strokeColor: modelData.danger ? "#FCA5A5" : shellRoot.themeTextPrimary
                                iconName: modelData.iconName || ""
                                svgPath: modelData.svg
                            }

                            // Floating label on hover to the left of the tile
                            Rectangle {
                                visible: pwrTileM.containsMouse
                                anchors.right: parent.left
                                anchors.rightMargin: 14
                                anchors.verticalCenter: parent.verticalCenter
                                width: tipTxt.implicitWidth + 18
                                height: 28
                                radius: 14
                                color: shellRoot.themeSurfaceSolid
                                border.width: 1
                                border.color: shellRoot.themeRim

                                Text {
                                    id: tipTxt
                                    anchors.centerIn: parent
                                    text: modelData.label
                                    color: modelData.danger ? "#FCA5A5" : shellRoot.themeTextPrimary
                                    font.family: shellRoot.uiFont
                                    font.pixelSize: 11
                                    font.weight: Font.SemiBold
                                }
                            }

                            MouseArea {
                                id: pwrTileM
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    shellRoot.powerMenuOpen = false;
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
