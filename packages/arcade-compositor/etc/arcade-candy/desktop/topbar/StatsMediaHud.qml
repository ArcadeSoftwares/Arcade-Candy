import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Mpris
import Quickshell.Wayland
import "../components"

// 4. Liquid-Edge Center Tabbed HUD (Performance, Media, Notifications, User)
PanelWindow {
    required property var shellRoot
    required property var targetScreen
    required property bool isPrimary
    visible: isPrimary && statsHudCard.opacity > 0.01
    screen: targetScreen
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true }
    margins.top: 31
    implicitWidth: 500
    implicitHeight: statsBody.height + 24

    Item {
        id: statsHudCard
        anchors.fill: parent
        opacity: shellRoot.statsHudOpen ? 1 : 0
        transform: Translate {
            y: shellRoot.statsHudOpen ? 0 : -20
            Behavior on y { NumberAnimation { duration: 200; easing.type: Easing.InOutCubic } }
        }
        Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.InOutCubic } }

        CornerFillet { fillColor: shellRoot.themeSurfaceSolid; anchors.top: parent.top; anchors.right: statsBody.left; filletSize: 16; rotation: 90 }
        CornerFillet { fillColor: shellRoot.themeSurfaceSolid; anchors.top: parent.top; anchors.left: statsBody.right; filletSize: 16; rotation: 0 }

        Rectangle {
            id: statsBody
            anchors.top: parent.top
            anchors.horizontalCenter: parent.horizontalCenter
            width: 460
            height: hudMainCol.implicitHeight + 28
            radius: 22
            color: shellRoot.themeSurfaceSolid
            Behavior on height { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

            Rectangle {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: 22
                color: shellRoot.themeSurfaceSolid
            }

            Column {
                id: hudMainCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 14
                spacing: 12

                // Top Tab Bar (matching Image 2)
                Row {
                    width: parent.width
                    height: 46

                    Repeater {
                        model: [
                            { id: "performance", label: "Performance", svg: "M12 2 A10 10 0 1 0 12 22 A10 10 0 1 0 12 2 Z M12 12 L16 8" },
                            { id: "media", label: "Media", svg: "M9 18 L9 5 L21 3 L21 16 M9 18 A3 3 0 1 1 3 18 A3 3 0 1 1 9 18 M21 16 A3 3 0 1 1 15 16 A3 3 0 1 1 21 16" },
                            { id: "notifications", label: "Notifications", svg: "M18 8 A6 6 0 0 0 6 8 C6 15 3 17 3 17 L21 17 C21 17 18 15 18 8 M13.73 21 A2 2 0 0 1 10.27 21" }
                        ]

                        delegate: Item {
                            required property var modelData
                            readonly property bool active: shellRoot.activeHudTab === modelData.id
                            width: hudMainCol.width / 3
                            height: 46

                            Column {
                                anchors.centerIn: parent
                                spacing: 4

                                Item {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: 22; height: 18
                                    VectorIcon {
                                        anchors.centerIn: parent
                                        iconSize: 15
                                        strokeColor: active ? shellRoot.themeAccent : shellRoot.themeTextMuted
                                        svgPath: modelData.svg
                                    }

                                    // Unread badge on Notifications tab
                                    Rectangle {
                                        visible: modelData.id === "notifications" && (shellRoot.notificationHistory.length + shellRoot.activeDownloads.length) > 0
                                        anchors.top: parent.top
                                        anchors.right: parent.right
                                        anchors.topMargin: -2
                                        anchors.rightMargin: -4
                                        width: 8; height: 8; radius: 4
                                        color: shellRoot.themeAccent
                                    }
                                }

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: modelData.label
                                    color: active ? shellRoot.themeTextPrimary : shellRoot.themeTextMuted
                                    font.family: shellRoot.uiFont
                                    font.pixelSize: 11
                                    font.weight: active ? Font.SemiBold : Font.Normal
                                }
                            }

                            Rectangle {
                                visible: active
                                anchors.bottom: parent.bottom
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: 64
                                height: 2
                                radius: 1
                                color: shellRoot.themeAccent
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: shellRoot.activeHudTab = modelData.id
                            }
                        }
                    }
                }

                Rectangle { width: parent.width; height: 1; color: shellRoot.themeRim }

                // TAB 1: Performance (Circular Gauges)
                Row {
                    visible: shellRoot.activeHudTab === "performance"
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 32
                    height: 112

                    // CPU Circular Gauge
                    Item {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 96; height: 96
                        Canvas {
                            anchors.fill: parent
                            property real pct: (parseInt(shellRoot.cpuText, 10) || 0) / 100.0
                            onPctChanged: requestPaint()
                            onPaint: {
                                var ctx = getContext("2d");
                                ctx.clearRect(0, 0, width, height);
                                var cx = width / 2, cy = height / 2, r = width / 2 - 7;
                                ctx.lineWidth = 6;
                                ctx.lineCap = "round";
                                ctx.strokeStyle = "#24FFFFFF";
                                ctx.beginPath(); ctx.arc(cx, cy, r, 0.75 * Math.PI, 2.25 * Math.PI); ctx.stroke();
                                ctx.strokeStyle = shellRoot.themeAccent;
                                ctx.beginPath(); ctx.arc(cx, cy, r, 0.75 * Math.PI, (0.75 + 1.5 * Math.max(0.03, Math.min(1, pct))) * Math.PI); ctx.stroke();
                            }
                        }
                        Column {
                            anchors.centerIn: parent
                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: shellRoot.cpuText; color: shellRoot.themeTextPrimary; font.family: shellRoot.uiFont; font.pixelSize: 18; font.weight: Font.Bold }
                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: "CPU Usage"; color: shellRoot.themeTextMuted; font.family: shellRoot.uiFont; font.pixelSize: 10 }
                        }
                    }

                    // RAM Circular Gauge
                    Item {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 96; height: 96
                        Canvas {
                            anchors.fill: parent
                            property real pct: (parseInt(shellRoot.ramText, 10) || 0) / 100.0
                            onPctChanged: requestPaint()
                            onPaint: {
                                var ctx = getContext("2d");
                                ctx.clearRect(0, 0, width, height);
                                var cx = width / 2, cy = height / 2, r = width / 2 - 7;
                                ctx.lineWidth = 6;
                                ctx.lineCap = "round";
                                ctx.strokeStyle = "#24FFFFFF";
                                ctx.beginPath(); ctx.arc(cx, cy, r, 0.75 * Math.PI, 2.25 * Math.PI); ctx.stroke();
                                ctx.strokeStyle = "#C084FC";
                                ctx.beginPath(); ctx.arc(cx, cy, r, 0.75 * Math.PI, (0.75 + 1.5 * Math.max(0.03, Math.min(1, pct))) * Math.PI); ctx.stroke();
                            }
                        }
                        Column {
                            anchors.centerIn: parent
                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: shellRoot.ramText; color: shellRoot.themeTextPrimary; font.family: shellRoot.uiFont; font.pixelSize: 18; font.weight: Font.Bold }
                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: "Memory"; color: shellRoot.themeTextMuted; font.family: shellRoot.uiFont; font.pixelSize: 10 }
                        }
                    }
                }

                // TAB 2: Media Controls
                Column {
                    visible: shellRoot.activeHudTab === "media"
                    width: parent.width
                    spacing: 10

                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                        text: shellRoot.activePlayer ? (shellRoot.activePlayer.trackTitle || "Playing Media") : "No Active Media"
                        color: shellRoot.themeTextPrimary
                        font.family: shellRoot.uiFont
                        font.pixelSize: 14
                        font.weight: Font.Bold
                    }
                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                        text: shellRoot.activePlayer ? (shellRoot.activePlayer.trackArtist || shellRoot.activePlayer.identity || "") : "Play audio or video to control it here"
                        color: shellRoot.themeTextMuted
                        font.family: shellRoot.uiFont
                        font.pixelSize: 11
                    }
                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 14
                        Rectangle {
                            width: 36; height: 36; radius: 18
                            color: prevM.containsMouse ? shellRoot.themePillHover : shellRoot.themePillBg
                            VectorIcon { anchors.centerIn: parent; iconSize: 14; strokeColor: shellRoot.themeTextPrimary; svgPath: "M19 20 L9 12 L19 4 Z M5 19 L5 5" }
                            MouseArea { id: prevM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: if (shellRoot.activePlayer && shellRoot.activePlayer.canGoPrevious) shellRoot.activePlayer.previous() }
                        }
                        Rectangle {
                            width: 42; height: 42; radius: 21
                            color: shellRoot.themeAccent
                            VectorIcon {
                                anchors.centerIn: parent; iconSize: 16; strokeColor: "#FFFFFF"
                                svgPath: (shellRoot.activePlayer && shellRoot.activePlayer.playbackState === MprisPlaybackState.Playing)
                                    ? "M6 4 L10 4 L10 20 L6 20 Z M14 4 L18 4 L18 20 L14 20 Z"
                                    : "M6 4 L20 12 L6 20 Z"
                            }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: if (shellRoot.activePlayer && shellRoot.activePlayer.canTogglePlaying) shellRoot.activePlayer.togglePlaying() }
                        }
                        Rectangle {
                            width: 36; height: 36; radius: 18
                            color: nextM.containsMouse ? shellRoot.themePillHover : shellRoot.themePillBg
                            VectorIcon { anchors.centerIn: parent; iconSize: 14; strokeColor: shellRoot.themeTextPrimary; svgPath: "M5 4 L15 12 L5 20 Z M19 5 L19 19" }
                            MouseArea { id: nextM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: if (shellRoot.activePlayer && shellRoot.activePlayer.canGoNext) shellRoot.activePlayer.next() }
                        }
                    }
                }

                // TAB 3: Notifications & Active Downloads
                Column {
                    visible: shellRoot.activeHudTab === "notifications"
                    width: parent.width
                    spacing: 8

                    Item {
                        width: parent.width
                        height: 22
                        Text {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            text: shellRoot.activeDownloads.length > 0 ? "Active Downloads & History" : "Recent Notifications"
                            color: shellRoot.themeTextMuted
                            font.family: shellRoot.uiFont
                            font.pixelSize: 11
                            font.weight: Font.SemiBold
                        }
                        Text {
                            visible: shellRoot.notificationHistory.length > 0
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Clear All"
                            color: shellRoot.themeAccent
                            font.family: shellRoot.uiFont
                            font.pixelSize: 11
                            font.weight: Font.SemiBold
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: shellRoot.clearAllNotifications() }
                        }
                    }

                    // Active Downloads
                    Repeater {
                        model: shellRoot.activeDownloads
                        delegate: Rectangle {
                            required property var modelData
                            width: hudMainCol.width
                            height: 48
                            radius: 12
                            color: shellRoot.themePillBg
                            border.width: 1
                            border.color: shellRoot.themeAccent

                            Column {
                                anchors.fill: parent
                                anchors.margins: 8
                                spacing: 5
                                Row {
                                    width: parent.width
                                    spacing: 8
                                    Text {
                                        width: parent.width - 110
                                        elide: Text.ElideRight
                                        text: "Downloading " + modelData.cleanName
                                        color: shellRoot.themeTextPrimary
                                        font.family: shellRoot.uiFont
                                        font.pixelSize: 12
                                        font.weight: Font.SemiBold
                                    }
                                    Text {
                                        width: 102
                                        horizontalAlignment: Text.AlignRight
                                        text: modelData.sizeText
                                        color: shellRoot.themeTextMuted
                                        font.family: shellRoot.uiFont
                                        font.pixelSize: 11
                                    }
                                }
                                Rectangle {
                                    width: parent.width; height: 4; radius: 2; color: shellRoot.themeSurfaceSolid; clip: true
                                    Rectangle {
                                        width: parent.width * 0.4; height: parent.height; radius: 2; color: shellRoot.themeAccent
                                        SequentialAnimation on x {
                                            loops: Animation.Infinite
                                            running: shellRoot.statsHudOpen && shellRoot.activeHudTab === "notifications" && shellRoot.activeDownloads.length > 0
                                            NumberAnimation { from: -160; to: hudMainCol.width; duration: 1100; easing.type: Easing.InOutCubic }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Text {
                        visible: shellRoot.notificationHistory.length === 0 && shellRoot.activeDownloads.length === 0
                        width: parent.width
                        height: 64
                        verticalAlignment: Text.AlignVCenter
                        horizontalAlignment: Text.AlignHCenter
                        text: "No notifications yet"
                        color: shellRoot.themeTextMuted
                        font.family: shellRoot.uiFont
                        font.pixelSize: 12
                    }

                    Repeater {
                        model: shellRoot.notificationHistory.slice(0, 4)
                        delegate: Rectangle {
                            required property var modelData
                            width: hudMainCol.width
                            height: 44
                            radius: 12
                            color: hMa.containsMouse ? shellRoot.themePillHover : shellRoot.themePillBg

                            Row {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                spacing: 8

                                VectorIcon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    iconSize: 14
                                    strokeColor: shellRoot.themeAccent
                                    svgPath: modelData.iconSvg || "M12 2 A10 10 0 1 0 12 22 A10 10 0 1 0 12 2 Z M12 16 L12 12 M12 8 L12.01 8"
                                }
                                Column {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width - 48
                                    Text { width: parent.width; elide: Text.ElideRight; text: modelData.title; color: shellRoot.themeTextPrimary; font.family: shellRoot.uiFont; font.pixelSize: 12; font.weight: Font.SemiBold }
                                    Text { width: parent.width; elide: Text.ElideRight; text: modelData.body; color: shellRoot.themeTextMuted; font.family: shellRoot.uiFont; font.pixelSize: 10 }
                                }
                                VectorIcon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    iconSize: 11
                                    strokeColor: shellRoot.themeTextMuted
                                    svgPath: "M18 6 L6 18 M6 6 L18 18"
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: shellRoot.dismissNotification(modelData.id) }
                                }
                            }

                            MouseArea {
                                id: hMa
                                anchors.fill: parent
                                anchors.rightMargin: 24
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (modelData.openPath) Quickshell.execDetached(["xdg-open", modelData.openPath]);
                                    shellRoot.dismissNotification(modelData.id);
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
