import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../components"

// 13. Centered iOS-Style Folder / Item Properties Modal
PanelWindow {
    required property var shellRoot
    required property var targetScreen
    required property bool isPrimary
    visible: isPrimary && shellRoot.propsModalOpen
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
            onClicked: shellRoot.propsModalOpen = false
        }

        Rectangle {
            anchors.centerIn: parent
            width: 360
            height: propsCol.implicitHeight + 36
            radius: 26
            color: shellRoot.themeSurface
            border.width: 1
            border.color: shellRoot.themeRim
            antialiasing: true
            scale: shellRoot.propsModalOpen ? 1.0 : 0.92
            Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }

            MouseArea {
                anchors.fill: parent
                onPressed: mouse => mouse.accepted = true
            }

            Column {
                id: propsCol
                anchors.fill: parent
                anchors.margins: 18
                spacing: 12

                Row {
                    width: parent.width
                    spacing: 12

                    Image {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 44
                        height: 44
                        source: shellRoot.propsModalData.iconPath ? ("file://" + shellRoot.themedIconPath(shellRoot.propsModalData.iconPath)) : ""
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        visible: status === Image.Ready
                    }

                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 56
                        spacing: 2

                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            text: shellRoot.propsModalData.label || ""
                            color: shellRoot.themeTextPrimary
                            font.family: shellRoot.uiFont
                            font.pixelSize: 15
                            font.weight: Font.Bold
                        }

                        Text {
                            width: parent.width
                            text: shellRoot.propsModalData.kind === "dir" ? "Folder • ~/Desktop" : "Item • ~/Desktop"
                            color: shellRoot.themeTextMuted
                            font.family: shellRoot.uiFont
                            font.pixelSize: 11
                        }
                    }
                }

                Rectangle { width: parent.width; height: 1; color: shellRoot.themeRim }

                Repeater {
                    model: [
                        { k: "Size", v: shellRoot.propsModalData.sizeStr || "—" },
                        { k: "Contents", v: shellRoot.propsModalData.contentsStr || "—" },
                        { k: "Modified", v: shellRoot.propsModalData.modifiedStr || "—" },
                        { k: "File System", v: shellRoot.propsModalData.fsType || "—" },
                        { k: "Storage", v: shellRoot.propsModalData.freeStr || "—" }
                    ]
                    delegate: Row {
                        required property var modelData
                        width: propsCol.width
                        spacing: 8

                        Text {
                            width: 86
                            text: modelData.k
                            color: shellRoot.themeTextMuted
                            font.family: shellRoot.uiFont
                            font.pixelSize: 12
                            font.weight: Font.Medium
                        }

                        Text {
                            width: parent.width - 94
                            elide: Text.ElideRight
                            text: modelData.v
                            color: shellRoot.themeTextPrimary
                            font.family: shellRoot.uiFont
                            font.pixelSize: 12
                        }
                    }
                }

                Rectangle {
                    width: parent.width
                    height: 6
                    radius: 3
                    color: shellRoot.themePillBg

                    Rectangle {
                        width: parent.width * Math.max(0, Math.min(1, (shellRoot.propsModalData.usedPct || 0) / 100))
                        height: parent.height
                        radius: 3
                        color: shellRoot.themeAccent
                    }
                }

                Rectangle {
                    width: parent.width
                    height: 38
                    radius: 19
                    color: propsOkM.containsMouse ? shellRoot.themeAccent : shellRoot.themeAccentSoft

                    Text {
                        anchors.centerIn: parent
                        text: "Done"
                        color: shellRoot.themeTextPrimary
                        font.family: shellRoot.uiFont
                        font.pixelSize: 13
                        font.weight: Font.SemiBold
                    }

                    MouseArea {
                        id: propsOkM
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: shellRoot.propsModalOpen = false
                    }
                }
            }
        }
    }
}
