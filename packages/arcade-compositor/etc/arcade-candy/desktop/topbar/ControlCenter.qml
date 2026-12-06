import QtQuick
import Quickshell
import Quickshell.Wayland
import "../components"

// 5. GNOME Quick-Settings-Style Right Control Center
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
    implicitWidth: 364
    implicitHeight: controlCol.implicitHeight + 44

    property bool wifiExpanded: false
    property bool powerExpanded: false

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
            width: 340
            height: controlCol.implicitHeight + 28
            radius: 22
            color: shellRoot.themeSurfaceSolid
            Behavior on height { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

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

                // 1. Top Row: Battery/User Pill + Screenshot, Settings, Lock, Power
                Item {
                    width: parent.width
                    height: 32

                    Rectangle {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        height: 30
                        width: battRow.implicitWidth + 20
                        radius: 15
                        color: shellRoot.themePillBg

                        Row {
                            id: battRow
                            anchors.centerIn: parent
                            spacing: 6

                            VectorIcon {
                                anchors.verticalCenter: parent.verticalCenter
                                iconSize: 14
                                strokeColor: shellRoot.themeTextPrimary
                                svgPath: shellRoot.hasBattery
                                    ? "M2 7 L18 7 L18 17 L2 17 Z M22 10 L22 14"
                                    : "M20 21 L20 19 A4 4 0 0 0 16 15 L8 15 A4 4 0 0 0 4 19 L4 21 M12 11 A4 4 0 1 0 12 3 A4 4 0 1 0 12 11"
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: shellRoot.hasBattery ? (shellRoot.batteryPct + "%") : shellRoot.currentUser
                                color: shellRoot.themeTextPrimary
                                font.family: shellRoot.uiFont
                                font.pixelSize: 12
                                font.weight: Font.SemiBold
                            }
                        }
                    }

                    Row {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 8

                        Repeater {
                            model: [
                                { id: "shot", svg: "M23 19 A2 2 0 0 1 21 21 L3 21 A2 2 0 0 1 1 19 L1 8 A2 2 0 0 1 3 6 L7 6 L9 3 L15 3 L17 6 L21 6 A2 2 0 0 1 23 8 Z M12 17 A4 4 0 1 0 12 9 A4 4 0 1 0 12 17" },
                                { id: "settings", svg: "M12 15 A3 3 0 1 0 12 9 A3 3 0 1 0 12 15 M19.4 15 A1.65 1.65 0 0 0 19.73 16.82 L19.79 16.88 A2 2 0 1 1 16.96 19.71 L16.9 19.65 A1.65 1.65 0 0 0 15.08 19.32 A1.65 1.65 0 0 0 14 20.83 L14 21 A2 2 0 1 1 10 21 L10 20.91 A1.65 1.65 0 0 0 8.92 19.4 A1.65 1.65 0 0 0 7.1 19.73 L7.04 19.79 A2 2 0 1 1 4.21 16.96 L4.27 16.9 A1.65 1.65 0 0 0 4.6 15.08 A1.65 1.65 0 0 0 3.09 14 L3 14 A2 2 0 1 1 3 10 L3.09 10 A1.65 1.65 0 0 0 4.6 8.92 A1.65 1.65 0 0 0 4.27 7.1 L4.21 7.04 A2 2 0 1 1 7.04 4.21 L7.1 4.27 A1.65 1.65 0 0 0 8.92 4.6 L9 4.6 A1.65 1.65 0 0 0 10 3.09 L10 3 A2 2 0 1 1 14 3 L14 3.09 A1.65 1.65 0 0 0 15.08 4.6 A1.65 1.65 0 0 0 16.9 4.27 L16.96 4.21 A2 2 0 1 1 19.79 7.04 L19.73 7.1 A1.65 1.65 0 0 0 19.4 8.92 L19.4 9 A1.65 1.65 0 0 0 20.91 10 L21 10 A2 2 0 1 1 21 14 L20.91 14 A1.65 1.65 0 0 0 19.4 15 Z" },
                                { id: "lock", svg: "M6 11 L18 11 L18 20 L6 20 Z M8 11 L8 7 A4 4 0 0 1 16 7 L16 11" },
                                { id: "power", svg: "M18.36 6.64 A9 9 0 1 1 5.64 6.64 M12 2 L12 12" }
                            ]

                            delegate: Rectangle {
                                required property var modelData
                                width: 32; height: 32; radius: 16
                                color: (modelData.id === "power" && powerExpanded)
                                    ? shellRoot.themeAccent
                                    : (hdrBtnM.containsMouse ? shellRoot.themePillHover : shellRoot.themePillBg)
                                Behavior on color { ColorAnimation { duration: 140 } }

                                VectorIcon {
                                    anchors.centerIn: parent
                                    iconSize: 15
                                    strokeColor: (modelData.id === "power" && powerExpanded) ? "#FFFFFF" : shellRoot.themeTextPrimary
                                    svgPath: modelData.svg
                                }

                                MouseArea {
                                    id: hdrBtnM
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (modelData.id === "shot") {
                                            shellRoot.controlMenuOpen = false;
                                            Quickshell.execDetached(["sh", "-c", "mkdir -p \"$HOME/Pictures\" && grim -g \"$(slurp)\" \"$HOME/Pictures/Screenshot-$(date +%Y%m%d-%H%M%S).png\""]);
                                        } else if (modelData.id === "settings") {
                                            shellRoot.controlMenuOpen = false;
                                            shellRoot.toggleSettings();
                                        } else if (modelData.id === "lock") {
                                            shellRoot.controlMenuOpen = false;
                                            shellRoot.triggerLock();
                                        } else if (modelData.id === "power") {
                                            powerExpanded = !powerExpanded;
                                            if (powerExpanded) wifiExpanded = false;
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // 1b. Inline Liquid Power & Session Drawer
                Rectangle {
                    id: powerDrawer
                    width: parent.width
                    height: powerExpanded ? (powerDrawerCol.implicitHeight + 16) : 0
                    opacity: powerExpanded ? 1.0 : 0.0
                    visible: height > 0.5
                    clip: true
                    radius: 16
                    color: shellRoot.themePillBg
                    Behavior on height { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                    Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.InOutCubic } }

                    Column {
                        id: powerDrawerCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 8
                        spacing: 4

                        Repeater {
                            model: {
                                const items = [
                                    { label: "Lock Screen", svg: "M6 11 L18 11 L18 20 L6 20 Z M8 11 L8 7 A4 4 0 0 1 16 7 L16 11", action: "lock", danger: false },
                                    { label: "Log Out / Change Session", svg: "M9 21 L5 21 A2 2 0 0 1 3 19 L3 5 A2 2 0 0 1 5 3 L9 3 M16 17 L21 12 L16 7 M21 12 L9 12", action: "session", danger: false }
                                ];
                                if (shellRoot.isLiveBoot)
                                    items.push({ label: "Install Arcade OS", svg: "M12 3 L12 15 M7 10 L12 15 L17 10 M4 19 L20 19", action: "install", danger: false });
                                items.push({ label: "Restart", svg: "M23 4 L23 10 L17 10 M20.49 15 A9 9 0 1 1 18.37 5.64 L23 10", action: "reboot", danger: false });
                                items.push({ label: "Shut Down", svg: "M18.36 6.64 A9 9 0 1 1 5.64 6.64 M12 2 L12 12", action: "poweroff", danger: true });
                                return items;
                            }

                            delegate: Rectangle {
                                required property var modelData
                                width: powerDrawerCol.width
                                height: 34
                                radius: 10
                                color: pwrItemM.containsMouse
                                    ? (modelData.danger ? "#4D991B1B" : shellRoot.themePillHover)
                                    : "transparent"
                                Behavior on color { ColorAnimation { duration: 120 } }

                                Row {
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.left: parent.left
                                    anchors.leftMargin: 10
                                    spacing: 10

                                    VectorIcon {
                                        anchors.verticalCenter: parent.verticalCenter
                                        iconSize: 14
                                        strokeColor: modelData.danger && pwrItemM.containsMouse ? "#FCA5A5" : shellRoot.themeTextPrimary
                                        svgPath: modelData.svg
                                    }
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: modelData.label
                                        color: modelData.danger && pwrItemM.containsMouse ? "#FCA5A5" : shellRoot.themeTextPrimary
                                        font.family: shellRoot.uiFont
                                        font.pixelSize: 12
                                        font.weight: Font.Medium
                                    }
                                }

                                MouseArea {
                                    id: pwrItemM
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        powerExpanded = false;
                                        shellRoot.controlMenuOpen = false;
                                        shellRoot.executeLauncherItem({ isCommand: true, action: modelData.action });
                                    }
                                }
                            }
                        }
                    }
                }

                // 2. Horizontal Volume Slider
                Item {
                    width: parent.width
                    height: 28

                    readonly property real ratio: Math.max(0, Math.min(1, shellRoot.volPct / 100))

                    Rectangle {
                        id: volMuteBtn
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        width: 26; height: 26; radius: 13
                        color: volMuteM.containsMouse ? shellRoot.themePillHover : "transparent"

                        VectorIcon {
                            anchors.centerIn: parent
                            iconSize: 15
                            strokeColor: shellRoot.themeTextPrimary
                            svgPath: shellRoot.volMuted
                                ? "M11 5 L6 9 L2 9 L2 15 L6 15 L11 19 Z M23 9 L17 15 M17 9 L23 15"
                                : "M11 5 L6 9 L2 9 L2 15 L6 15 L11 19 Z M15.54 8.46 A5 5 0 0 1 15.54 15.54"
                        }

                        MouseArea {
                            id: volMuteM
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (shellRoot.audioSink && shellRoot.audioSink.audio)
                                    shellRoot.audioSink.audio.muted = !shellRoot.audioSink.audio.muted;
                            }
                        }
                    }

                    Item {
                        anchors.left: volMuteBtn.right
                        anchors.leftMargin: 8
                        anchors.right: volPctLbl.left
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        height: 24

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width
                            height: 5
                            radius: 2.5
                            color: shellRoot.themePillBg

                            Rectangle {
                                width: Math.max(5, parent.width * parent.parent.parent.ratio)
                                height: parent.height
                                radius: 2.5
                                color: shellRoot.volMuted ? shellRoot.themeTextMuted : shellRoot.themeAccent
                            }
                        }

                        Rectangle {
                            width: 16; height: 16; radius: 8
                            color: "#FFFFFF"
                            border.width: 1; border.color: shellRoot.themeRim
                            anchors.verticalCenter: parent.verticalCenter
                            x: Math.max(0, Math.min(parent.width - width, (parent.width - width) * parent.parent.ratio))
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: mouse => {
                                if (shellRoot.audioSink && shellRoot.audioSink.audio) {
                                    shellRoot.audioSink.audio.muted = false;
                                    shellRoot.audioSink.audio.volume = Math.max(0, Math.min(1, mouse.x / width));
                                }
                            }
                            onPositionChanged: mouse => {
                                if (pressed && shellRoot.audioSink && shellRoot.audioSink.audio) {
                                    shellRoot.audioSink.audio.muted = false;
                                    shellRoot.audioSink.audio.volume = Math.max(0, Math.min(1, mouse.x / width));
                                }
                            }
                        }
                    }

                    Text {
                        id: volPctLbl
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: 34
                        horizontalAlignment: Text.AlignRight
                        text: shellRoot.volMuted ? "Mute" : (shellRoot.volPct + "%")
                        color: shellRoot.themeTextMuted
                        font.family: shellRoot.uiFont
                        font.pixelSize: 11
                    }
                }

                // 3. Horizontal Brightness Slider (when supported)
                Item {
                    visible: shellRoot.hasBrightness
                    width: parent.width
                    height: 28

                    readonly property real ratio: Math.max(0, Math.min(1, shellRoot.brightnessPct / 100))

                    VectorIcon {
                        id: brIcon
                        anchors.left: parent.left
                        anchors.leftMargin: 5
                        anchors.verticalCenter: parent.verticalCenter
                        iconSize: 15
                        strokeColor: shellRoot.themeTextPrimary
                        svgPath: "M12 7 A5 5 0 1 0 12 17 A5 5 0 1 0 12 7 M12 2 L12 4 M12 20 L12 22 M4.93 4.93 L6.34 6.34 M17.66 17.66 L19.07 19.07 M2 12 L4 12 M20 12 L22 12 M4.93 19.07 L6.34 17.66 M17.66 6.34 L19.07 4.93"
                    }

                    Item {
                        anchors.left: brIcon.right
                        anchors.leftMargin: 13
                        anchors.right: brPctLbl.left
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        height: 24

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width
                            height: 5
                            radius: 2.5
                            color: shellRoot.themePillBg

                            Rectangle {
                                width: Math.max(5, parent.width * parent.parent.parent.ratio)
                                height: parent.height
                                radius: 2.5
                                color: shellRoot.themeAccent
                            }
                        }

                        Rectangle {
                            width: 16; height: 16; radius: 8
                            color: "#FFFFFF"
                            border.width: 1; border.color: shellRoot.themeRim
                            anchors.verticalCenter: parent.verticalCenter
                            x: Math.max(0, Math.min(parent.width - width, (parent.width - width) * parent.parent.ratio))
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: mouse => {
                                const pct = Math.max(5, Math.min(100, Math.round((mouse.x / width) * 100)));
                                shellRoot.brightnessPct = pct;
                                Quickshell.execDetached(["brightnessctl", "set", pct + "%"]);
                            }
                            onPositionChanged: mouse => {
                                if (pressed) {
                                    const pct = Math.max(5, Math.min(100, Math.round((mouse.x / width) * 100)));
                                    shellRoot.brightnessPct = pct;
                                    Quickshell.execDetached(["brightnessctl", "set", pct + "%"]);
                                }
                            }
                        }
                    }

                    Text {
                        id: brPctLbl
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: 34
                        horizontalAlignment: Text.AlignRight
                        text: shellRoot.brightnessPct + "%"
                        color: shellRoot.themeTextMuted
                        font.family: shellRoot.uiFont
                        font.pixelSize: 11
                    }
                }

                // 4. Quick Toggle Pill Grid (Row 1: Wi-Fi + Bluetooth Split Pills)
                Row {
                    width: parent.width
                    spacing: 10

                    // Wi-Fi Split Pill
                    Rectangle {
                        width: (parent.width - 10) / 2
                        height: 46
                        radius: 23
                        color: shellRoot.wifiEnabled ? shellRoot.themeAccent : shellRoot.themePillBg
                        clip: true
                        Behavior on color { ColorAnimation { duration: 150 } }

                        Row {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.leftMargin: 14
                            anchors.right: wifiArrowBtn.left
                            anchors.rightMargin: 4
                            spacing: 9

                            VectorIcon {
                                anchors.verticalCenter: parent.verticalCenter
                                iconSize: 15
                                strokeColor: shellRoot.wifiEnabled ? "#FFFFFF" : shellRoot.themeTextPrimary
                                svgPath: "M5 12.55 A11 11 0 0 1 19 12.55 M1.42 9 A16 16 0 0 1 22.58 9 M8.53 16.11 A6 6 0 0 1 15.47 16.11 M12 20 L12.01 20"
                            }

                            Column {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - 26
                                Text {
                                    text: "Wi-Fi"
                                    color: shellRoot.wifiEnabled ? "#FFFFFF" : shellRoot.themeTextPrimary
                                    font.family: shellRoot.uiFont
                                    font.pixelSize: 12
                                    font.weight: Font.SemiBold
                                }
                                Text {
                                    width: parent.width
                                    elide: Text.ElideRight
                                    text: shellRoot.netLabel
                                    color: shellRoot.wifiEnabled ? "#D9FFFFFF" : shellRoot.themeTextMuted
                                    font.family: shellRoot.uiFont
                                    font.pixelSize: 10
                                }
                            }
                        }

                        MouseArea {
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            anchors.left: parent.left
                            anchors.right: wifiArrowBtn.left
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                const next = shellRoot.wifiEnabled ? "off" : "on";
                                Quickshell.execDetached(["sh", "-c", "nmcli radio wifi " + next]);
                                shellRoot.wifiEnabled = !shellRoot.wifiEnabled;
                                if (!shellRoot.wifiEnabled) wifiExpanded = false;
                            }
                        }

                        Rectangle {
                            id: wifiArrowBtn
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            anchors.right: parent.right
                            width: 34
                            color: shellRoot.wifiEnabled ? "#22FFFFFF" : "#14FFFFFF"

                            VectorIcon {
                                anchors.centerIn: parent
                                iconSize: 12
                                strokeColor: shellRoot.wifiEnabled ? "#FFFFFF" : shellRoot.themeTextPrimary
                                svgPath: wifiExpanded ? "M6 9 L12 15 L18 9" : "M9 6 L15 12 L9 18"
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    wifiExpanded = !wifiExpanded;
                                    if (wifiExpanded) shellRoot.scanWifi();
                                }
                            }
                        }
                    }

                    // Bluetooth Split Pill
                    Rectangle {
                        width: (parent.width - 10) / 2
                        height: 46
                        radius: 23
                        color: shellRoot.btPowered ? shellRoot.themeAccent : shellRoot.themePillBg
                        clip: true
                        Behavior on color { ColorAnimation { duration: 150 } }

                        Row {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.leftMargin: 14
                            anchors.right: btArrowBtn.left
                            anchors.rightMargin: 4
                            spacing: 9

                            VectorIcon {
                                anchors.verticalCenter: parent.verticalCenter
                                iconSize: 15
                                strokeColor: shellRoot.btPowered ? "#FFFFFF" : shellRoot.themeTextPrimary
                                svgPath: "M6.5 6.5 L17.5 17.5 L12 23 L12 1 L17.5 6.5 L6.5 17.5"
                            }

                            Column {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - 26
                                Text {
                                    text: "Bluetooth"
                                    color: shellRoot.btPowered ? "#FFFFFF" : shellRoot.themeTextPrimary
                                    font.family: shellRoot.uiFont
                                    font.pixelSize: 12
                                    font.weight: Font.SemiBold
                                }
                                Text {
                                    text: shellRoot.btPowered ? "On" : "Off"
                                    color: shellRoot.btPowered ? "#D9FFFFFF" : shellRoot.themeTextMuted
                                    font.family: shellRoot.uiFont
                                    font.pixelSize: 10
                                }
                            }
                        }

                        MouseArea {
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            anchors.left: parent.left
                            anchors.right: btArrowBtn.left
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                const next = shellRoot.btPowered ? "off" : "on";
                                Quickshell.execDetached(["sh", "-c", "bluetoothctl power " + next]);
                                shellRoot.btPowered = !shellRoot.btPowered;
                            }
                        }

                        Rectangle {
                            id: btArrowBtn
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            anchors.right: parent.right
                            width: 34
                            color: shellRoot.btPowered ? "#22FFFFFF" : "#14FFFFFF"

                            VectorIcon {
                                anchors.centerIn: parent
                                iconSize: 12
                                strokeColor: shellRoot.btPowered ? "#FFFFFF" : shellRoot.themeTextPrimary
                                svgPath: "M9 6 L15 12 L9 18"
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    shellRoot.controlMenuOpen = false;
                                    shellRoot.toggleSettings();
                                }
                            }
                        }
                    }
                }

                // Inline Expandable Wi-Fi Networks Drawer
                Rectangle {
                    width: parent.width
                    height: (wifiExpanded && shellRoot.wifiEnabled) ? (wifiDrawerCol.implicitHeight + 16) : 0
                    opacity: (wifiExpanded && shellRoot.wifiEnabled) ? 1.0 : 0.0
                    visible: height > 0.5
                    clip: true
                    radius: 16
                    color: shellRoot.themePillBg
                    Behavior on height { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                    Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.InOutCubic } }

                    Column {
                        id: wifiDrawerCol
                        anchors.fill: parent
                        anchors.margins: 8
                        spacing: 4

                        Item {
                            width: parent.width
                            height: 22
                            Text {
                                anchors.left: parent.left
                                anchors.leftMargin: 6
                                anchors.verticalCenter: parent.verticalCenter
                                text: "WI-FI NETWORKS"
                                color: shellRoot.themeTextMuted
                                font.family: shellRoot.uiFont
                                font.pixelSize: 10
                                font.weight: Font.SemiBold
                            }
                            Text {
                                anchors.right: parent.right
                                anchors.rightMargin: 6
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Scan"
                                color: shellRoot.themeAccent
                                font.family: shellRoot.uiFont
                                font.pixelSize: 10
                                font.weight: Font.SemiBold
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: shellRoot.scanWifi()
                                }
                            }
                        }

                        Text {
                            visible: shellRoot.wifiNetworks.length === 0
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "Scanning for networks..."
                            color: shellRoot.themeTextMuted
                            font.family: shellRoot.uiFont
                            font.pixelSize: 11
                        }

                        Repeater {
                            model: shellRoot.wifiNetworks
                            delegate: Rectangle {
                                required property var modelData
                                width: wifiDrawerCol.width
                                height: 30
                                radius: 10
                                color: wifiItemM.containsMouse ? shellRoot.themePillHover : (modelData.active ? shellRoot.themeAccentSoft : "transparent")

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
                                        width: wifiDrawerCol.width - 70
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
                }

                // 5. Quick Toggle Pill Grid (Row 2: Dark Style + Wobbly Windows)
                Row {
                    width: parent.width
                    spacing: 10

                    // Dark Style Pill
                    Rectangle {
                        width: (parent.width - 10) / 2
                        height: 46
                        radius: 23
                        color: shellRoot.isDarkTheme ? shellRoot.themeAccent : shellRoot.themePillBg
                        Behavior on color { ColorAnimation { duration: 150 } }

                        Row {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.leftMargin: 14
                            spacing: 9

                            VectorIcon {
                                anchors.verticalCenter: parent.verticalCenter
                                iconSize: 15
                                strokeColor: shellRoot.isDarkTheme ? "#FFFFFF" : shellRoot.themeTextPrimary
                                svgPath: "M21 12.79 A9 9 0 1 1 11.21 3 A7 7 0 0 0 21 12.79 Z"
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Dark Style"
                                color: shellRoot.isDarkTheme ? "#FFFFFF" : shellRoot.themeTextPrimary
                                font.family: shellRoot.uiFont
                                font.pixelSize: 12
                                font.weight: Font.SemiBold
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: shellRoot.setLightDarkMode(!shellRoot.isDarkTheme)
                        }
                    }

                    // 24-Hour Clock / Keyboard Pill
                    Rectangle {
                        width: (parent.width - 10) / 2
                        height: 46
                        radius: 23
                        color: shellRoot.use24HourClock ? shellRoot.themeAccent : shellRoot.themePillBg
                        Behavior on color { ColorAnimation { duration: 150 } }

                        Row {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.leftMargin: 14
                            spacing: 9

                            VectorIcon {
                                anchors.verticalCenter: parent.verticalCenter
                                iconSize: 15
                                strokeColor: shellRoot.use24HourClock ? "#FFFFFF" : shellRoot.themeTextPrimary
                                svgPath: "M12 2 A10 10 0 1 0 12 22 A10 10 0 1 0 12 2 Z M12 6 L12 12 L16 14"
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "24-Hour Time"
                                color: shellRoot.use24HourClock ? "#FFFFFF" : shellRoot.themeTextPrimary
                                font.family: shellRoot.uiFont
                                font.pixelSize: 12
                                font.weight: Font.SemiBold
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: shellRoot.use24HourClock = !shellRoot.use24HourClock
                        }
                    }
                }
            }
        }
    }
}
