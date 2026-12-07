import QtQuick
import Quickshell
import Quickshell.Wayland
import "../components"

// Top-Right Liquid-Edge Notification & Download Center
PanelWindow {
    required property var shellRoot
    required property var targetScreen
    required property bool isPrimary
    readonly property bool hasContent: shellRoot.notifications.length > 0 || shellRoot.activeDownloads.length > 0
    visible: isPrimary && !shellRoot.controlMenuOpen && !shellRoot.dndEnabled && (notifCard.opacity > 0.01 || notifBody.height > 1)
    screen: targetScreen
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; right: true }
    margins.top: 31
    margins.right: 8
    implicitWidth: 364
    implicitHeight: notifCard.targetHeight + 28

    Item {
        id: notifCard
        anchors.fill: parent
        readonly property int targetHeight: notifCol.implicitHeight + 20
        readonly property real edgeFactor: Math.max(0.0, Math.min(1.0, notifBody.height / 24.0))
        opacity: hasContent ? 1.0 : 0.0
        Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

        HoverHandler {
            onHoveredChanged: shellRoot.notifHovered = hovered
        }

        // Concave liquid fillets merging notification panel into top bar and 8px right border
        CornerFillet {
            fillColor: shellRoot.themeSurfaceSolid
            anchors.top: parent.top
            anchors.right: notifBody.left
            filletSize: 18
            rotation: 90
            opacity: notifCard.edgeFactor
        }
        CornerFillet {
            fillColor: shellRoot.themeSurfaceSolid
            anchors.top: notifBody.bottom
            anchors.right: notifBody.right
            filletSize: 18
            rotation: 90
            opacity: notifCard.edgeFactor
        }

        Rectangle {
            id: notifBody
            anchors.top: parent.top
            anchors.right: parent.right
            width: 340
            height: hasContent ? notifCard.targetHeight : 0
            radius: 20
            color: shellRoot.themeSurfaceSolid
            clip: true
            Behavior on height { NumberAnimation { duration: 300; easing.type: Easing.OutQuint } }

            // Flatten top & right edges so it merges flush into top bar & right frame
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

                // Active Downloads (Liquid Card with Progress)
                Repeater {
                    model: shellRoot.activeDownloads
                    delegate: Rectangle {
                        id: dlCard
                        required property var modelData
                        width: notifCol.width
                        height: dlCol.implicitHeight + 18
                        radius: 14
                        color: shellRoot.themePillBg
                        border.width: 1
                        border.color: shellRoot.themeAccent

                        property real enterProg: 0
                        Component.onCompleted: enterProg = 1
                        Behavior on enterProg { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                        opacity: enterProg
                        scale: 0.94 + 0.06 * enterProg

                        Column {
                            id: dlCol
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.margins: 10
                            spacing: 7

                            Row {
                                width: parent.width
                                spacing: 10

                                Rectangle {
                                    width: 32; height: 32; radius: 16
                                    color: shellRoot.themeAccentSoft
                                    border.width: 1; border.color: shellRoot.themeAccent

                                    VectorIcon {
                                        anchors.centerIn: parent
                                        iconSize: 15
                                        strokeColor: shellRoot.themeAccent
                                        svgPath: "M12 3 L12 15 M7 10 L12 15 L17 10 M4 19 L20 19"
                                    }
                                }

                                Column {
                                    width: parent.width - 44
                                    spacing: 1
                                    Text {
                                        width: parent.width
                                        elide: Text.ElideRight
                                        text: "Downloading " + dlCard.modelData.cleanName
                                        color: shellRoot.themeTextPrimary
                                        font.family: shellRoot.uiFont
                                        font.pixelSize: 12
                                        font.weight: Font.Bold
                                    }
                                    Text {
                                        text: dlCard.modelData.sizeText
                                        color: shellRoot.themeTextMuted
                                        font.family: shellRoot.uiFont
                                        font.pixelSize: 11
                                    }
                                }
                            }

                            Rectangle {
                                width: parent.width
                                height: 4
                                radius: 2
                                color: shellRoot.themeSurfaceSolid
                                clip: true

                                Rectangle {
                                    id: dlPulseBar
                                    width: parent.width * 0.42
                                    height: parent.height
                                    radius: 2
                                    color: shellRoot.themeAccent
                                    SequentialAnimation on x {
                                        loops: Animation.Infinite
                                        running: shellRoot.activeDownloads.length > 0
                                        NumberAnimation { from: -dlPulseBar.width; to: dlCol.width; duration: 1050; easing.type: Easing.InOutCubic }
                                    }
                                }
                            }
                        }
                    }
                }

                // Liquid Notification Cards with Entry Transition
                Repeater {
                    model: shellRoot.notifications
                    delegate: Rectangle {
                        id: nItem
                        required property var modelData
                        readonly property bool isCritical: modelData.urgency === 2
                        width: notifCol.width
                        height: nRow.implicitHeight + 18
                        radius: 14
                        color: nMa.containsMouse ? shellRoot.themePillHover : shellRoot.themePillBg
                        border.width: 1
                        border.color: isCritical ? "#88EF4444" : shellRoot.themeRim
                        Behavior on color { ColorAnimation { duration: 140 } }

                        property real enterProg: 0
                        Component.onCompleted: enterProg = 1
                        Behavior on enterProg { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                        opacity: enterProg
                        scale: 0.94 + 0.06 * enterProg
                        transform: Translate {
                            y: (1.0 - nItem.enterProg) * -10
                        }

                        Row {
                            id: nRow
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.margins: 10
                            spacing: 10

                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 32; height: 32; radius: 16
                                color: nItem.isCritical ? "#28EF4444" : shellRoot.themeAccentSoft
                                border.width: 1
                                border.color: nItem.isCritical ? "#EF4444" : shellRoot.themeAccent

                                VectorIcon {
                                    anchors.centerIn: parent
                                    iconSize: 15
                                    strokeColor: nItem.isCritical ? "#FCA5A5" : shellRoot.themeAccent
                                    svgPath: nItem.modelData.iconSvg || "M18 8 A6 6 0 0 0 6 8 C6 15 3 17 3 17 L21 17 C21 17 18 15 18 8 M13.73 21 A2 2 0 0 1 10.27 21"
                                }
                            }

                            Column {
                                anchors.verticalCenter: parent.verticalCenter
                                width: nRow.width - 70
                                spacing: 2

                                Row {
                                    width: parent.width
                                    spacing: 6
                                    Text {
                                        width: parent.width - 36
                                        elide: Text.ElideRight
                                        text: nItem.modelData.title || "Notification"
                                        color: shellRoot.themeTextPrimary
                                        font.family: shellRoot.uiFont
                                        font.pixelSize: 12
                                        font.weight: Font.Bold
                                    }
                                    Text {
                                        width: 30
                                        horizontalAlignment: Text.AlignRight
                                        text: "now"
                                        color: shellRoot.themeTextMuted
                                        font.family: shellRoot.uiFont
                                        font.pixelSize: 10
                                    }
                                }

                                Text {
                                    visible: (nItem.modelData.body || "").length > 0
                                    width: parent.width
                                    text: nItem.modelData.body || ""
                                    color: shellRoot.themeTextMuted
                                    font.family: shellRoot.uiFont
                                    font.pixelSize: 11
                                    wrapMode: Text.WordWrap
                                    elide: Text.ElideRight
                                    maximumLineCount: 2
                                }
                            }

                            Rectangle {
                                anchors.top: parent.top
                                width: 22; height: 22; radius: 11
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

                        MouseArea {
                            id: nMa
                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            anchors.right: parent.right
                            anchors.rightMargin: 30
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (nItem.modelData.openPath) Quickshell.execDetached(["xdg-open", nItem.modelData.openPath]);
                                shellRoot.dismissNotification(nItem.modelData.id);
                            }
                        }
                    }
                }
            }
        }
    }
}
