import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../components"

// Screenshot & Screen Recorder Overlay (Picker + Recording Pill + Post-Capture Actions)
PanelWindow {
    required property var shellRoot
    required property var targetScreen
    required property bool isPrimary
    visible: isPrimary && (shellRoot.capturePickerOpen || shellRoot.captureResultOpen)
    screen: targetScreen
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }

    // 1. Capture Picker Bar (Top Center)
    Rectangle {
        visible: shellRoot.capturePickerOpen
        anchors.top: parent.top
        anchors.topMargin: 48
        anchors.horizontalCenter: parent.horizontalCenter
        width: pickerRow.implicitWidth + 24
        height: 52
        radius: 26
        color: shellRoot.themeSurfaceSolid
        border.width: 1
        border.color: shellRoot.themeRim

        Row {
            id: pickerRow
            anchors.centerIn: parent
            spacing: 8

            Repeater {
                model: [
                    { id: "ss-region", label: "Area SS", svg: "M6 2 L6 6 L2 6 M18 2 L18 6 L22 6 M6 22 L6 18 L2 18 M18 22 L18 18 L22 18 M8 8 L16 8 L16 16 L8 16 Z" },
                    { id: "ss-full", label: "Full SS", svg: "M2 4 L22 4 L22 18 L2 18 Z M8 21 L16 21 M12 18 L12 21" },
                    { id: "rec-region", label: "Record Area", svg: "M12 12 m-6 0 a6 6 0 1 0 12 0 a6 6 0 1 0 -12 0" },
                    { id: "rec-full", label: "Record Screen", svg: "M23 7 L16 12 L23 17 Z M1 5 L15 5 L15 19 L1 19 Z" }
                ]

                delegate: Rectangle {
                    required property var modelData
                    height: 36
                    width: pItemRow.implicitWidth + 20
                    radius: 18
                    color: pMa.containsMouse ? shellRoot.themeAccent : shellRoot.themePillBg
                    Behavior on color { ColorAnimation { duration: 120 } }

                    Row {
                        id: pItemRow
                        anchors.centerIn: parent
                        spacing: 6

                        VectorIcon {
                            anchors.verticalCenter: parent.verticalCenter
                            iconSize: 14
                            strokeColor: pMa.containsMouse ? "#FFFFFF" : (modelData.id.indexOf("rec-") === 0 ? "#F87171" : shellRoot.themeTextPrimary)
                            svgPath: modelData.svg
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: modelData.label
                            color: pMa.containsMouse ? "#FFFFFF" : shellRoot.themeTextPrimary
                            font.family: shellRoot.uiFont
                            font.pixelSize: 12
                            font.weight: Font.SemiBold
                        }
                    }

                    MouseArea {
                        id: pMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: shellRoot.startCapture(modelData.id)
                    }
                }
            }

            Rectangle {
                width: 36; height: 36; radius: 18
                color: pCloseM.containsMouse ? "#44EF4444" : shellRoot.themePillBg

                VectorIcon {
                    anchors.centerIn: parent
                    iconSize: 13
                    strokeColor: shellRoot.themeTextPrimary
                    svgPath: "M18 6 L6 18 M6 6 L18 18"
                }

                MouseArea {
                    id: pCloseM
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: shellRoot.capturePickerOpen = false
                }
            }
        }
    }

    // 2. Post-Capture Preview & Actions Card
    Rectangle {
        visible: shellRoot.captureResultOpen
        anchors.fill: parent
        color: "#66000000"

        MouseArea {
            anchors.fill: parent
            onClicked: shellRoot.discardCapture()
        }

        Rectangle {
            anchors.centerIn: parent
            width: 380
            height: resCol.implicitHeight + 32
            radius: 22
            color: shellRoot.themeSurfaceSolid
            border.width: 1
            border.color: shellRoot.themeRim

            MouseArea {
                anchors.fill: parent
                onPressed: mouse => mouse.accepted = true
            }

            Column {
                id: resCol
                anchors.fill: parent
                anchors.margins: 16
                spacing: 12

                Text {
                    text: shellRoot.captureIsVideo ? "Screen Recording Ready" : "Screenshot Captured"
                    color: shellRoot.themeTextPrimary
                    font.family: shellRoot.uiFont
                    font.pixelSize: 15
                    font.weight: Font.Bold
                }

                // Thumbnail Preview (for Screenshots)
                Rectangle {
                    visible: !shellRoot.captureIsVideo && shellRoot.captureTempPath !== ""
                    width: parent.width
                    height: 180
                    radius: 14
                    color: shellRoot.themePillBg
                    clip: true

                    Image {
                        anchors.fill: parent
                        anchors.margins: 4
                        source: (!shellRoot.captureIsVideo && shellRoot.captureTempPath !== "")
                            ? ("file://" + shellRoot.captureTempPath)
                            : ""
                        fillMode: Image.PreserveAspectFit
                        cache: false
                    }
                }

                // Video Recording Banner (for Screen Recordings)
                Rectangle {
                    visible: shellRoot.captureIsVideo
                    width: parent.width
                    height: 74
                    radius: 14
                    color: shellRoot.themePillBg

                    Row {
                        anchors.centerIn: parent
                        spacing: 10
                        VectorIcon {
                            anchors.verticalCenter: parent.verticalCenter
                            iconSize: 22
                            strokeColor: shellRoot.themeAccent
                            svgPath: "M23 7 L16 12 L23 17 Z M1 5 L15 5 L15 19 L1 19 Z"
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "MP4 Recording Ready to Save"
                            color: shellRoot.themeTextPrimary
                            font.family: shellRoot.uiFont
                            font.pixelSize: 13
                            font.weight: Font.SemiBold
                        }
                    }
                }

                // Action Buttons
                Row {
                    width: parent.width
                    spacing: 8

                    // Copy (Screenshots)
                    Rectangle {
                        visible: !shellRoot.captureIsVideo
                        height: 36
                        width: (parent.width - 24) / 4
                        radius: 12
                        color: cpM.containsMouse ? shellRoot.themePillHover : shellRoot.themePillBg
                        Text { anchors.centerIn: parent; text: "Copy"; color: shellRoot.themeTextPrimary; font.family: shellRoot.uiFont; font.pixelSize: 12; font.weight: Font.SemiBold }
                        MouseArea { id: cpM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: shellRoot.copyCapture() }
                    }

                    // Save
                    Rectangle {
                        height: 36
                        width: shellRoot.captureIsVideo ? ((parent.width - 8) / 2) : ((parent.width - 24) / 4)
                        radius: 12
                        color: svM.containsMouse ? shellRoot.themePillHover : shellRoot.themePillBg
                        Text { anchors.centerIn: parent; text: "Save"; color: shellRoot.themeTextPrimary; font.family: shellRoot.uiFont; font.pixelSize: 12; font.weight: Font.SemiBold }
                        MouseArea { id: svM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: shellRoot.saveCapture(false) }
                    }

                    // Copy & Save (Screenshots)
                    Rectangle {
                        visible: !shellRoot.captureIsVideo
                        height: 36
                        width: (parent.width - 24) / 4 + 12
                        radius: 12
                        color: shellRoot.themeAccent
                        Text { anchors.centerIn: parent; text: "Copy & Save"; color: "#FFFFFF"; font.family: shellRoot.uiFont; font.pixelSize: 11; font.weight: Font.Bold }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: shellRoot.saveCapture(true) }
                    }

                    // Discard
                    Rectangle {
                        height: 36
                        width: shellRoot.captureIsVideo ? ((parent.width - 8) / 2) : ((parent.width - 24) / 4 - 12)
                        radius: 12
                        color: dsM.containsMouse ? "#44EF4444" : shellRoot.themePillBg
                        Text { anchors.centerIn: parent; text: "Discard"; color: "#FCA5A5"; font.family: shellRoot.uiFont; font.pixelSize: 12; font.weight: Font.SemiBold }
                        MouseArea { id: dsM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: shellRoot.discardCapture() }
                    }
                }
            }
        }
    }
}
