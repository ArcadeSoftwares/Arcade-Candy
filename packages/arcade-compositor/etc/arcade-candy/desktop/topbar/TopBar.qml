import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../components"

// 2. Top Bar (32px bar + 3px transparent bottom gap = 35px exclusive zone)
Scope {
    required property var shellRoot
    required property var targetScreen
    required property bool isPrimary

    PanelWindow {
        id: topBarWindow
        visible: isPrimary
        screen: targetScreen
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Auto
        implicitHeight: 35
        anchors { top: true; left: true; right: true }
        margins.left: -11
        margins.right: -11

        Rectangle {
            anchors { top: parent.top; left: parent.left; right: parent.right }
            height: 32
            color: shellRoot.themeSurfaceSolid
            border.width: 0
            opacity: shellRoot.uiEnter
            transform: Translate { y: (1.0 - shellRoot.uiEnter) * -32 }

            // Visible 8x8 Canvas attached to QQuickWindow so dynamic wallpaper sampling always fires in Qt6
            Canvas {
                id: themeProbeCanvas
                width: 8
                height: 8
                opacity: 0.001
                property string activeUrl: ""

                Connections {
                    target: root
                    function onThemeProbeRequestChanged() {
                        const url = shellRoot.themeProbeRequest;
                        if (!url) return;
                        if (themeProbeCanvas.activeUrl && themeProbeCanvas.activeUrl !== url)
                            themeProbeCanvas.unloadImage(themeProbeCanvas.activeUrl);
                        themeProbeCanvas.activeUrl = url;
                        themeProbeCanvas.loadImage(url);
                    }
                }

                Component.onCompleted: {
                    if (shellRoot.themeProbeRequest) {
                        activeUrl = shellRoot.themeProbeRequest;
                        loadImage(activeUrl);
                    }
                }

                onImageLoaded: {
                    if (!activeUrl || !isImageLoaded(activeUrl) || !shellRoot.dynamicTheme) return;
                    const ctx = getContext("2d");
                    ctx.clearRect(0, 0, 8, 8);
                    ctx.drawImage(activeUrl, 0, 0, 8, 8);
                    const data = ctx.getImageData(0, 0, 8, 8).data;

                    let sumR = 0, sumG = 0, sumB = 0;
                    let bestScore = -1, bestH = 215, bestS = 0.0;
                    const count = data.length / 4;
                    for (let i = 0; i < data.length; i += 4) {
                        const r = data[i], g = data[i + 1], b = data[i + 2];
                        sumR += r; sumG += g; sumB += b;
                        const hsl = shellRoot.rgbToHsl(r, g, b);
                        const lumWeight = 1.0 - Math.abs(hsl[2] - 0.50) * 1.3;
                        const score = hsl[1] * Math.max(0.15, lumWeight);
                        if (score > bestScore) {
                            bestScore = score;
                            bestH = hsl[0];
                            bestS = hsl[1];
                        }
                    }
                    const avgHsl = shellRoot.rgbToHsl(sumR / count, sumG / count, sumB / count);
                    const isMonochrome = bestS < 0.14;
                    const surfH = isMonochrome ? avgHsl[0] : bestH;
                    const surfS = isMonochrome ? 0.06 : Math.min(0.32, Math.max(0.14, avgHsl[1] * 0.45));
                    const surfL = shellRoot.isDarkTheme ? 0.095 : 0.94;
                    const accH = isMonochrome ? 215 : bestH;
                    const accS = isMonochrome ? 0.24 : Math.min(0.88, Math.max(0.55, bestS));
                    const accL = isMonochrome ? (shellRoot.isDarkTheme ? 0.72 : 0.42) : (shellRoot.isDarkTheme ? 0.60 : 0.48);

                    shellRoot.customHue = accH;
                    shellRoot.themeSurfaceSolid = shellRoot.hslToHex(surfH, surfS, surfL);
                    shellRoot.themeAccent = shellRoot.hslToHex(accH, accS, accL);
                    shellRoot.saveThemePrefs();
                    unloadImage(activeUrl);
                }
            }

            // LEFT: White Arch/Arcade Logo (like macOS Apple menu) + Active App Name
            Row {
                anchors.left: parent.left
                anchors.leftMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                spacing: 10

                Rectangle {
                    id: brandBtn
                    anchors.verticalCenter: parent.verticalCenter
                    height: 24
                    width: 30
                    radius: 12
                    color: "transparent"

                    Image {
                        anchors.centerIn: parent
                        width: 16
                        height: 16
                        source: "file:///usr/share/plymouth/themes/arcade/logo.png"
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        visible: status === Image.Ready
                    }

                    Image {
                        anchors.centerIn: parent
                        width: 16
                        height: 16
                        source: "file:///usr/share/calamares/branding/arcade/arcade-logo.png"
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        visible: status === Image.Ready && parent.children[0].status !== Image.Ready
                    }
                }

                // Clean KDE-style Active Application Name (no extra menu clutter)
                Text {
                    visible: shellRoot.activeAppName.length > 0
                    anchors.verticalCenter: parent.verticalCenter
                    text: shellRoot.activeAppName
                    color: shellRoot.themeTextPrimary
                    font.family: shellRoot.uiFont
                    font.pixelSize: 13
                    font.weight: Font.Bold
                }
            }

            // CENTER: Full Day, Date & Time (click toggles System/Media HUD)
            Rectangle {
                anchors.centerIn: parent
                height: 26
                width: centerClockText.implicitWidth + 20
                radius: 13
                color: shellRoot.statsHudOpen ? shellRoot.themePillHover : (centerClockMouse.containsMouse ? shellRoot.themePillBg : "transparent")
                clip: true
                Behavior on width { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                Behavior on color { ColorAnimation { duration: 150 } }

                Text {
                    id: centerClockText
                    anchors.centerIn: parent
                    text: Qt.formatDate(clock.date, "ddd MMM d") + "  " + Qt.formatTime(clock.date, shellRoot.use24HourClock ? "HH:mm" : "h:mm AP")
                    color: shellRoot.themeTextPrimary
                    font.family: shellRoot.uiFont
                    font.pixelSize: 12
                    font.weight: Font.SemiBold
                }

                MouseArea {
                    id: centerClockMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        const next = !shellRoot.statsHudOpen;
                        shellRoot.closeAllPopups();
                        shellRoot.statsHudOpen = next;
                    }
                }
            }

            // RECORDING INDICATOR PILL (Top-Right, left of status cluster)
            Rectangle {
                id: recBarPill
                visible: shellRoot.isRecording
                anchors.right: rightStatusCluster.left
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                height: 24
                width: recBarRow.implicitWidth + 16
                radius: 12
                color: "#33EF4444"
                border.width: 1
                border.color: "#88EF4444"

                Row {
                    id: recBarRow
                    anchors.centerIn: parent
                    spacing: 7

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 8; height: 8; radius: 4
                        color: "#EF4444"
                        SequentialAnimation on opacity {
                            loops: Animation.Infinite
                            running: shellRoot.isRecording
                            NumberAnimation { to: 0.25; duration: 550 }
                            NumberAnimation { to: 1.0; duration: 550 }
                        }
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: {
                            const m = Math.floor(shellRoot.recSeconds / 60);
                            const s = shellRoot.recSeconds % 60;
                            return "REC " + (m < 10 ? "0" : "") + m + ":" + (s < 10 ? "0" : "") + s;
                        }
                        color: "#FCA5A5"
                        font.family: shellRoot.uiFont
                        font.pixelSize: 11
                        font.weight: Font.Bold
                    }

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 40; height: 18; radius: 9
                        color: stopBarM.containsMouse ? "#DC2626" : "#EF4444"
                        Text {
                            anchors.centerIn: parent
                            text: "Stop"
                            color: "#FFFFFF"
                            font.family: shellRoot.uiFont
                            font.pixelSize: 10
                            font.weight: Font.Bold
                        }
                        MouseArea {
                            id: stopBarM
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: shellRoot.stopRecording()
                        }
                    }
                }
            }

            // RIGHT: Notification/Windows + Wi-Fi + Bluetooth + Battery (laptop)
            Rectangle {
                id: rightStatusCluster
                anchors.right: parent.right
                anchors.rightMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                height: 26
                width: rightStatusRow.implicitWidth + 16
                radius: 13
                color: shellRoot.controlMenuOpen ? shellRoot.themePillHover : (rightStatusMouse.containsMouse ? shellRoot.themePillBg : "transparent")
                Behavior on color { ColorAnimation { duration: 150 } }

                Row {
                    id: rightStatusRow
                    anchors.centerIn: parent
                    spacing: 11

                    // Open windows / bell indicator
                    VectorIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        iconSize: 14
                        strokeColor: shellRoot.liveToplevels.length > 0 ? shellRoot.themeTextPrimary : shellRoot.themeTextMuted
                        svgPath: "M18 8 A6 6 0 0 0 6 8 C6 15 3 17 3 17 L21 17 C21 17 18 15 18 8 M13.73 21 A2 2 0 0 1 10.27 21"
                    }

                    // Wi-Fi icon
                    VectorIcon {
                        visible: shellRoot.hasWifi
                        anchors.verticalCenter: parent.verticalCenter
                        iconSize: 14
                        strokeColor: shellRoot.wifiUp ? shellRoot.themeTextPrimary : shellRoot.themeTextMuted
                        svgPath: shellRoot.wifiEnabled
                            ? "M5 12.55 A11 11 0 0 1 19 12.55 M1.42 9 A16 16 0 0 1 22.58 9 M8.53 16.11 A6 6 0 0 1 15.47 16.11 M12 20 L12.01 20"
                            : "M1 1 L23 23 M16.72 11.06 A10.94 10.94 0 0 1 19 12.55 M5 12.55 A10.94 10.94 0 0 1 10.17 10.7 M10.71 5.05 A16 16 0 0 1 22.58 9 M1.42 9 A15.91 15.91 0 0 1 6.17 6.3 M8.53 16.11 A6 6 0 0 1 15.47 16.11 M12 20 L12.01 20"
                    }

                    // Bluetooth icon
                    VectorIcon {
                        visible: shellRoot.hasBluetooth
                        anchors.verticalCenter: parent.verticalCenter
                        iconSize: 13
                        strokeColor: shellRoot.btPowered ? shellRoot.themeAccent : shellRoot.themeTextMuted
                        svgPath: "M6.5 6.5 L17.5 17.5 L12 23 L12 1 L17.5 6.5 L6.5 17.5"
                    }

                    // Battery (only shown on laptops)
                    Row {
                        visible: shellRoot.hasBattery
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 4

                        VectorIcon {
                            anchors.verticalCenter: parent.verticalCenter
                            iconSize: 14
                            strokeColor: shellRoot.batteryCharging ? "#4ADE80" : (shellRoot.batteryPct <= 20 ? "#F87171" : shellRoot.themeTextPrimary)
                            svgPath: "M2 7 L18 7 L18 17 L2 17 Z M22 10 L22 14"
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: shellRoot.batteryPct + "%"
                            color: shellRoot.themeTextPrimary
                            font.family: shellRoot.uiFont
                            font.pixelSize: 11
                            font.weight: Font.Medium
                        }
                    }
                }

                MouseArea {
                    id: rightStatusMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        const next = !shellRoot.controlMenuOpen;
                        shellRoot.closeAllPopups();
                        shellRoot.controlMenuOpen = next;
                        if (next && !wifiScanProc.running)
                            wifiScanProc.running = true;
                    }
                }
            }
        }
    }

    // 2b. Transparent Click-Catcher when any top-bar/dock popup is open (closes popups on outside click)
    PanelWindow {
        visible: isPrimary && (shellRoot.systemMenuOpen || shellRoot.statsHudOpen || shellRoot.controlMenuOpen || shellRoot.appMenuOpen || shellRoot.spotlightOpen || shellRoot.dockMenuOpen || shellRoot.dockSettingsOpen)
        screen: targetScreen
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore
        anchors { top: true; bottom: true; left: true; right: true }

        MouseArea {
            anchors.fill: parent
            onPressed: shellRoot.closeAllPopups()
        }
    }

}
