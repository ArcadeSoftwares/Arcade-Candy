import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../components"

// 10. Centered Error Modal Popup
PanelWindow {
    required property var shellRoot
    required property var targetScreen
    required property bool isPrimary
    visible: isPrimary && shellRoot.errorModalOpen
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
            onClicked: shellRoot.errorModalOpen = false
        }

        Rectangle {
            id: errModalCard
            property bool copied: false
            anchors.centerIn: parent
            width: 320
            height: errCol.implicitHeight + 36
            radius: 28
            color: shellRoot.themeSurface
            border.width: 1
            border.color: shellRoot.themeRim
            antialiasing: true
            scale: shellRoot.errorModalOpen ? 1.0 : 0.92
            Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }

            MouseArea {
                anchors.fill: parent
                onPressed: mouse => mouse.accepted = true
            }

            Column {
                id: errCol
                anchors.fill: parent
                anchors.margins: 18
                spacing: 10

                Item {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 42
                    height: 42
                    readonly property color badgeColor: shellRoot.errorModalType === "warning" ? "#F59E0B" : (shellRoot.errorModalType === "info" ? "#38BDF8" : (shellRoot.errorModalType === "success" ? "#34D399" : "#FB7185"))
                    readonly property color badgeBg: shellRoot.errorModalType === "warning" ? "#26F59E0B" : (shellRoot.errorModalType === "info" ? "#2638BDF8" : (shellRoot.errorModalType === "success" ? "#2634D399" : "#26FB7185"))

                    Rectangle {
                        anchors.fill: parent
                        radius: 21
                        color: parent.badgeBg
                        border.width: 1
                        border.color: Qt.rgba(parent.badgeColor.r, parent.badgeColor.g, parent.badgeColor.b, 0.35)

                        VectorIcon {
                            anchors.centerIn: parent
                            iconSize: 21
                            strokeColor: parent.parent.badgeColor
                            svgPath: shellRoot.errorModalType === "info"
                                ? "M12 16 L12 12 M12 8 L12.01 8 M22 12 A10 10 0 1 1 2 12 A10 10 0 1 1 22 12 Z"
                                : (shellRoot.errorModalType === "success"
                                    ? "M20 6 L9 17 L4 12"
                                    : (shellRoot.errorModalType === "warning"
                                        ? "M12 9 L12 13 M12 17 L12.01 17 M10.29 3.86 L1.82 18 A2 2 0 0 0 3.53 21 L20.47 21 A2 2 0 0 0 22.18 18 L13.71 3.86 A2 2 0 0 0 10.29 3.86 Z"
                                        : "M15 9 L9 15 M9 9 L15 15 M22 12 A10 10 0 1 1 2 12 A10 10 0 1 1 22 12 Z"))
                        }
                    }
                }

                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    text: shellRoot.errorModalTitle
                    color: shellRoot.themeTextPrimary
                    font.family: shellRoot.uiFont
                    font.pixelSize: 15
                    font.weight: Font.Bold
                }

                Text {
                    id: errMsgText
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    maximumLineCount: 8
                    elide: Text.ElideRight
                    text: shellRoot.errorModalMessage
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
                        color: errCopyMouse.containsMouse ? shellRoot.themePillHover : shellRoot.themePillBg

                        Text {
                            anchors.centerIn: parent
                            text: errModalCard.copied ? "Copied" : "Copy Details"
                            color: shellRoot.themeTextPrimary
                            font.family: shellRoot.uiFont
                            font.pixelSize: 13
                            font.weight: Font.SemiBold
                        }

                        MouseArea {
                            id: errCopyMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                const esc = (shellRoot.errorModalMessage || "").replace(/'/g, "'\\''");
                                Quickshell.execDetached(["sh", "-c", "printf '%s' '" + esc + "' | wl-copy 2>/dev/null || true"]);
                                errModalCard.copied = true;
                                copyResetTimer.restart();
                            }
                        }

                        Timer {
                            id: copyResetTimer
                            interval: 1500
                            onTriggered: errModalCard.copied = false
                        }
                    }

                    Rectangle {
                        width: (parent.width - 10) / 2
                        height: 38
                        radius: 19
                        color: errOkMouse.containsMouse ? shellRoot.themeAccent : shellRoot.themeAccentSoft

                        Text {
                            anchors.centerIn: parent
                            text: "OK"
                            color: shellRoot.themeTextPrimary
                            font.family: shellRoot.uiFont
                            font.pixelSize: 13
                            font.weight: Font.SemiBold
                        }

                        MouseArea {
                            id: errOkMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: shellRoot.errorModalOpen = false
                        }
                    }
                }
            }
        }
    }
}

