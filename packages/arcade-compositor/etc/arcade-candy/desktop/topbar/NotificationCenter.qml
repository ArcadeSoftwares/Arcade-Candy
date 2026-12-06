import QtQuick
import Quickshell
import Quickshell.Wayland
import "../components"

// Top-Right Liquid Notification Stack (GNOME-style stacked cards inside liquid container)
PanelWindow {
    required property var shellRoot
    required property var targetScreen
    required property bool isPrimary
    visible: isPrimary && !shellRoot.controlMenuOpen && notifCard.opacity > 0.01
    screen: targetScreen
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; right: true }
    margins.top: 31
    margins.right: 8
    implicitWidth: 364
    implicitHeight: notifCol.implicitHeight + 44

    Item {
        id: notifCard
        anchors.fill: parent
        opacity: shellRoot.notifications.length > 0 ? 1.0 : 0.0
        transform: Translate {
            y: shellRoot.notifications.length > 0 ? 0 : -16
            Behavior on y { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
        }
        Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.InOutCubic } }

        // Concave liquid fillets merging notification panel into top bar and 8px right border
        CornerFillet {
            fillColor: shellRoot.themeSurfaceSolid
            anchors.top: parent.top
            anchors.right: notifBody.left
            filletSize: 18
            rotation: 90
        }
        CornerFillet {
            fillColor: shellRoot.themeSurfaceSolid
            anchors.top: notifBody.bottom
            anchors.right: notifBody.right
            filletSize: 18
            rotation: 90
        }

        Rectangle {
            id: notifBody
            anchors.top: parent.top
            anchors.right: parent.right
            width: 340
            height: notifCol.implicitHeight + 20
            radius: 20
            color: shellRoot.themeSurfaceSolid
            Behavior on height { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

            Rectangle {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: 20
                color: shellRoot.themeSurfaceSolid
            }
            Rectangle {
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                anchors.right: parent.right
                width: 20
                color: shellRoot.themeSurfaceSolid
            }

            Column {
                id: notifCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 10
                spacing: 8

                Item {
                    visible: shellRoot.notifications.length > 1
                    width: parent.width
                    height: 22

                    Text {
                        anchors.left: parent.left
                        anchors.leftMargin: 6
                        anchors.verticalCenter: parent.verticalCenter
                        text: "NOTIFICATIONS (" + shellRoot.notifications.length + ")"
                        color: shellRoot.themeTextMuted
                        font.family: shellRoot.uiFont
                        font.pixelSize: 10
                        font.weight: Font.SemiBold
                    }

                    Text {
                        anchors.right: parent.right
                        anchors.rightMargin: 6
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Clear All"
                        color: shellRoot.themeAccent
                        font.family: shellRoot.uiFont
                        font.pixelSize: 10
                        font.weight: Font.SemiBold
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: shellRoot.clearAllNotifications()
                        }
                    }
                }

                Repeater {
                    model: shellRoot.notifications
                    delegate: Rectangle {
                        id: nItem
                        required property var modelData
                        property bool expanded: false
                        readonly property bool isCritical: modelData.urgency === 2
                        width: notifCol.width
                        height: nRow.implicitHeight + 18
                        radius: 14
                        color: nMa.containsMouse ? shellRoot.themePillHover : shellRoot.themePillBg
                        border.width: 1
                        border.color: isCritical ? "#88EF4444" : shellRoot.themeRim
                        Behavior on color { ColorAnimation { duration: 120 } }

                        Row {
                            id: nRow
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.margins: 10
                            spacing: 10

                            // Circular icon badge
                            Rectangle {
                                anchors.top: parent.top
                                width: 32
                                height: 32
                                radius: 16
                                color: nItem.isCritical ? "#28EF4444" : shellRoot.themeAccentSoft
                                border.width: 1
                                border.color: nItem.isCritical ? "#EF4444" : shellRoot.themeAccent

                                VectorIcon {
                                    anchors.centerIn: parent
                                    iconSize: 15
                                    strokeColor: nItem.isCritical ? "#FCA5A5" : shellRoot.themeAccent
                                    svgPath: nItem.modelData.iconSvg || "M12 2 A10 10 0 1 0 12 22 A10 10 0 1 0 12 2 Z M12 16 L12 12 M12 8 L12.01 8"
                                }
                            }

                            Column {
                                width: nRow.width - 94
                                spacing: 2

                                Row {
                                    width: parent.width
                                    spacing: 6
                                    Text {
                                        text: nItem.modelData.title || "Notification"
                                        color: shellRoot.themeTextPrimary
                                        font.family: shellRoot.uiFont
                                        font.pixelSize: 12
                                        font.weight: Font.Bold
                                        elide: Text.ElideRight
                                    }
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: (nItem.modelData.appName ? (nItem.modelData.appName + " • ") : "• ") + "now"
                                        color: shellRoot.themeTextMuted
                                        font.family: shellRoot.uiFont
                                        font.pixelSize: 10
                                    }
                                }

                                Text {
                                    width: parent.width
                                    text: nItem.modelData.body || ""
                                    color: shellRoot.themeTextMuted
                                    font.family: shellRoot.uiFont
                                    font.pixelSize: 11
                                    wrapMode: nItem.expanded ? Text.WordWrap : Text.NoWrap
                                    elide: nItem.expanded ? Text.ElideNone : Text.ElideRight
                                    maximumLineCount: nItem.expanded ? 6 : 1
                                }
                            }

                            // Expand + Dismiss buttons
                            Row {
                                anchors.top: parent.top
                                spacing: 2

                                Rectangle {
                                    width: 22
                                    height: 22
                                    radius: 11
                                    color: expMa.containsMouse ? shellRoot.themeSurfaceSolid : "transparent"

                                    VectorIcon {
                                        anchors.centerIn: parent
                                        iconSize: 11
                                        strokeColor: shellRoot.themeTextMuted
                                        svgPath: nItem.expanded ? "M18 15 L12 9 L6 15" : "M6 9 L12 15 L18 9"
                                    }

                                    MouseArea {
                                        id: expMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: nItem.expanded = !nItem.expanded
                                    }
                                }

                                Rectangle {
                                    width: 22
                                    height: 22
                                    radius: 11
                                    color: clsMa.containsMouse ? "#44EF4444" : "transparent"

                                    VectorIcon {
                                        anchors.centerIn: parent
                                        iconSize: 10
                                        strokeColor: clsMa.containsMouse ? "#FCA5A5" : shellRoot.themeTextMuted
                                        svgPath: "M18 6 L6 18 M6 6 L18 18"
                                    }

                                    MouseArea {
                                        id: clsMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: shellRoot.dismissNotification(nItem.modelData.id)
                                    }
                                }
                            }
                        }

                        MouseArea {
                            id: nMa
                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            anchors.right: parent.right
                            anchors.rightMargin: 54
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (nItem.modelData.openPath) {
                                    Quickshell.execDetached(["xdg-open", nItem.modelData.openPath]);
                                }
                                shellRoot.dismissNotification(nItem.modelData.id);
                            }
                        }
                    }
                }
            }
        }
    }
}
