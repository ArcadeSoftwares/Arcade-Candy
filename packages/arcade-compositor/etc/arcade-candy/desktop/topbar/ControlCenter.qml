import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../components"

// 5. Fluid Right Wi-Fi / Bluetooth / Volume / Brightness Control Center
PanelWindow {
    required property var shellRoot
    required property var targetScreen
    required property bool isPrimary
    visible: isPrimary && controlCard.opacity > 0.01
    screen: targetScreen
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; right: true }
    margins.top: 31
    margins.right: 8
    implicitWidth: 324
    implicitHeight: controlCol.implicitHeight + 44

    Item {
        id: controlCard
        anchors.fill: parent
        opacity: shellRoot.controlMenuOpen ? 1 : 0
        transform: Translate {
            y: shellRoot.controlMenuOpen ? 0 : -20
            Behavior on y { NumberAnimation { duration: 200; easing.type: Easing.InOutCubic } }
        }
        Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.InOutCubic } }

        // Concave liquid fillets merging control center into top bar and 8px right border
        CornerFillet {
            fillColor: shellRoot.themeSurfaceSolid
            anchors.top: parent.top
            anchors.right: controlBody.left
            filletSize: 18
            rotation: 90
        }
        CornerFillet {
            fillColor: shellRoot.themeSurfaceSolid
            anchors.top: controlBody.bottom
            anchors.right: controlBody.right
            filletSize: 18
            rotation: 90
        }

        Rectangle {
            id: controlBody
            anchors.top: parent.top
            anchors.right: parent.right
            width: 300
            height: controlCol.implicitHeight + 28
            radius: 20
            color: shellRoot.themeSurfaceSolid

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
            id: controlCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 14
            spacing: 12

            // Quick Toggles: Wi-Fi + Bluetooth
            Row {
                width: parent.width
                spacing: 10

                // Wi-Fi Tile
                Rectangle {
                    width: (parent.width - 10) / 2
                    height: 54
                    radius: 13
                    color: shellRoot.wifiEnabled ? shellRoot.themeAccentSoft : shellRoot.themePillBg
                    border.width: 1
                    border.color: shellRoot.wifiEnabled ? shellRoot.themeAccent : shellRoot.themeRim

                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.leftMargin: 10
                        spacing: 8

                        VectorIcon {
                            anchors.verticalCenter: parent.verticalCenter
                            iconSize: 16
                            strokeColor: shellRoot.wifiEnabled ? shellRoot.themeAccent : shellRoot.themeTextMuted
                            svgPath: "M5 12.55 A11 11 0 0 1 19 12.55 M1.42 9 A16 16 0 0 1 22.58 9 M8.53 16.11 A6 6 0 0 1 15.47 16.11 M12 20 L12.01 20"
                        }
                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            Text { text: "Wi-Fi"; color: shellRoot.themeTextPrimary; font.family: shellRoot.uiFont; font.pixelSize: 12; font.weight: Font.SemiBold }
                            Text { width: 82; elide: Text.ElideRight; text: shellRoot.netLabel; color: shellRoot.themeTextMuted; font.family: shellRoot.uiFont; font.pixelSize: 10 }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            const next = shellRoot.wifiEnabled ? "off" : "on";
                            Quickshell.execDetached(["sh", "-c", "nmcli radio wifi " + next]);
                            shellRoot.wifiEnabled = !shellRoot.wifiEnabled;
                        }
                    }
                }

                // Bluetooth Tile
                Rectangle {
                    width: (parent.width - 10) / 2
                    height: 54
                    radius: 13
                    color: shellRoot.btPowered ? shellRoot.themeAccentSoft : shellRoot.themePillBg
                    border.width: 1
                    border.color: shellRoot.btPowered ? shellRoot.themeAccent : shellRoot.themeRim

                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.leftMargin: 10
                        spacing: 8

                        VectorIcon {
                            anchors.verticalCenter: parent.verticalCenter
                            iconSize: 16
                            strokeColor: shellRoot.btPowered ? shellRoot.themeAccent : shellRoot.themeTextMuted
                            svgPath: "M6.5 6.5 L17.5 17.5 L12 23 L12 1 L17.5 6.5 L6.5 17.5"
                        }
                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            Text { text: "Bluetooth"; color: shellRoot.themeTextPrimary; font.family: shellRoot.uiFont; font.pixelSize: 12; font.weight: Font.SemiBold }
                            Text { text: shellRoot.btPowered ? "On" : "Off"; color: shellRoot.themeTextMuted; font.family: shellRoot.uiFont; font.pixelSize: 10 }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            const next = shellRoot.btPowered ? "off" : "on";
                            Quickshell.execDetached(["sh", "-c", "bluetoothctl power " + next]);
                            shellRoot.btPowered = !shellRoot.btPowered;
                        }
                    }
                }
            }

            // Nearby Wi-Fi Networks
            Column {
                visible: shellRoot.wifiEnabled && shellRoot.wifiNetworks.length > 0
                width: parent.width
                spacing: 4

                Text {
                    text: "WI-FI NETWORKS"
                    color: shellRoot.themeTextMuted
                    font.family: shellRoot.uiFont
                    font.pixelSize: 10
                    font.weight: Font.SemiBold
                }

                Repeater {
                    model: shellRoot.wifiNetworks
                    delegate: Rectangle {
                        required property var modelData
                        width: controlCol.width
                        height: 30
                        radius: 8
                        color: wifiItemM.containsMouse ? shellRoot.themePillHover : (modelData.active ? shellRoot.themePillBg : "transparent")

                        Row {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.leftMargin: 8
                            spacing: 8

                            VectorIcon {
                                anchors.verticalCenter: parent.verticalCenter
                                iconSize: 13
                                strokeColor: modelData.active ? shellRoot.themeAccent : shellRoot.themeTextMuted
                                svgPath: "M5 12.55 A11 11 0 0 1 19 12.55 M8.53 16.11 A6 6 0 0 1 15.47 16.11 M12 20 L12.01 20"
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                width: controlCol.width - 70
                                elide: Text.ElideRight
                                text: modelData.ssid
                                color: shellRoot.themeTextPrimary
                                font.family: shellRoot.uiFont
                                font.pixelSize: 11
                                font.weight: modelData.active ? Font.SemiBold : Font.Normal
                            }
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.right: parent.right
                            anchors.rightMargin: 8
                            text: modelData.signal + "%"
                            color: shellRoot.themeTextMuted
                            font.family: shellRoot.uiFont
                            font.pixelSize: 10
                        }

                        MouseArea {
                            id: wifiItemM
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Quickshell.execDetached(["nmcli", "dev", "wifi", "connect", modelData.ssid])
                        }
                    }
                }
            }

            // Vertical Pill Sliders (Sound + Brightness, matching Image 3)
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 28

                // Vertical Sound Slider
                Column {
                    spacing: 6
                    Item {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 30
                        height: 112

                        readonly property real ratio: Math.max(0, Math.min(1, shellRoot.volPct / 100))

                        Rectangle {
                            anchors.fill: parent
                            radius: 15
                            color: shellRoot.themePillBg

                            Rectangle {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                height: Math.max(30, parent.height * parent.parent.ratio)
                                radius: 15
                                color: shellRoot.volMuted ? shellRoot.themeTextMuted : shellRoot.themeAccent
                            }
                        }

                        Rectangle {
                            width: 30
                            height: 30
                            radius: 15
                            color: shellRoot.themeSurfaceSolid
                            border.width: 1
                            border.color: shellRoot.themeRim
                            y: Math.max(0, Math.min(parent.height - height, (parent.height - height) * (1 - parent.ratio)))

                            VectorIcon {
                                anchors.centerIn: parent
                                iconSize: 14
                                strokeColor: shellRoot.themeTextPrimary
                                svgPath: shellRoot.volMuted
                                    ? "M11 5 L6 9 L2 9 L2 15 L6 15 L11 19 Z M23 9 L17 15 M17 9 L23 15"
                                    : "M11 5 L6 9 L2 9 L2 15 L6 15 L11 19 Z M15.54 8.46 A5 5 0 0 1 15.54 15.54"
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: mouse => {
                                if (shellRoot.audioSink && shellRoot.audioSink.audio) {
                                    shellRoot.audioSink.audio.muted = false;
                                    shellRoot.audioSink.audio.volume = Math.max(0, Math.min(1, 1 - (mouse.y / height)));
                                }
                            }
                            onPositionChanged: mouse => {
                                if (pressed && shellRoot.audioSink && shellRoot.audioSink.audio) {
                                    shellRoot.audioSink.audio.muted = false;
                                    shellRoot.audioSink.audio.volume = Math.max(0, Math.min(1, 1 - (mouse.y / height)));
                                }
                            }
                        }
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: shellRoot.volMuted ? "Muted" : ("Sound " + shellRoot.volPct + "%")
                        color: shellRoot.themeTextMuted
                        font.family: shellRoot.uiFont
                        font.pixelSize: 10
                        font.weight: Font.Medium
                    }
                }

                // Vertical Brightness Slider (when supported)
                Column {
                    visible: shellRoot.hasBrightness
                    spacing: 6
                    Item {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 30
                        height: 112

                        readonly property real ratio: Math.max(0, Math.min(1, shellRoot.brightnessPct / 100))

                        Rectangle {
                            anchors.fill: parent
                            radius: 15
                            color: shellRoot.themePillBg

                            Rectangle {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                height: Math.max(30, parent.height * parent.parent.ratio)
                                radius: 15
                                color: shellRoot.themeAccent
                            }
                        }

                        Rectangle {
                            width: 30
                            height: 30
                            radius: 15
                            color: shellRoot.themeSurfaceSolid
                            border.width: 1
                            border.color: shellRoot.themeRim
                            y: Math.max(0, Math.min(parent.height - height, (parent.height - height) * (1 - parent.ratio)))

                            VectorIcon {
                                anchors.centerIn: parent
                                iconSize: 14
                                strokeColor: shellRoot.themeTextPrimary
                                svgPath: "M12 7 A5 5 0 1 0 12 17 A5 5 0 1 0 12 7 M12 2 L12 4 M12 20 L12 22 M4.93 4.93 L6.34 6.34 M17.66 17.66 L19.07 19.07 M2 12 L4 12 M20 12 L22 12 M4.93 19.07 L6.34 17.66 M17.66 6.34 L19.07 4.93"
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: mouse => {
                                const pct = Math.max(5, Math.min(100, Math.round((1 - (mouse.y / height)) * 100)));
                                shellRoot.brightnessPct = pct;
                                Quickshell.execDetached(["brightnessctl", "set", pct + "%"]);
                            }
                            onPositionChanged: mouse => {
                                if (pressed) {
                                    const pct = Math.max(5, Math.min(100, Math.round((1 - (mouse.y / height)) * 100)));
                                    shellRoot.brightnessPct = pct;
                                    Quickshell.execDetached(["brightnessctl", "set", pct + "%"]);
                                }
                            }
                        }
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "Bright " + shellRoot.brightnessPct + "%"
                        color: shellRoot.themeTextMuted
                        font.family: shellRoot.uiFont
                        font.pixelSize: 10
                        font.weight: Font.Medium
                    }
                }
            }
        }
        }
    }
}

