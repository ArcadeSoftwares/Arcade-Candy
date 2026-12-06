import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Mpris
import Quickshell.Wayland
import "../components"

// 4. Liquid-Edge Center Performance & Media HUD (expands flush from top bar with circular gauges like Image 3)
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
    implicitWidth: 460
    implicitHeight: 156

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
            anchors.bottom: parent.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            width: 420
            radius: 22
            color: shellRoot.themeSurfaceSolid

            Rectangle {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: 22
                color: shellRoot.themeSurfaceSolid
            }

            RowLayout {
                anchors.fill: parent
                anchors.margins: 18
                spacing: 16

                // CPU Circular Gauge
                Item {
                    Layout.preferredWidth: 88
                    Layout.preferredHeight: 88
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
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: shellRoot.cpuText; color: shellRoot.themeTextPrimary; font.family: shellRoot.uiFont; font.pixelSize: 16; font.weight: Font.Bold }
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: "CPU"; color: shellRoot.themeTextMuted; font.family: shellRoot.uiFont; font.pixelSize: 10 }
                    }
                }

                // RAM Circular Gauge
                Item {
                    Layout.preferredWidth: 88
                    Layout.preferredHeight: 88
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
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: shellRoot.ramText; color: shellRoot.themeTextPrimary; font.family: shellRoot.uiFont; font.pixelSize: 16; font.weight: Font.Bold }
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: "RAM"; color: shellRoot.themeTextMuted; font.family: shellRoot.uiFont; font.pixelSize: 10 }
                    }
                }

                Rectangle { width: 1; Layout.fillHeight: true; color: shellRoot.themeRim }

                // Media Info + Controls
                Column {
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignVCenter
                    spacing: 6
                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        text: shellRoot.activePlayer ? (shellRoot.activePlayer.trackTitle || "Playing Media") : "No Media Playing"
                        color: shellRoot.themeTextPrimary
                        font.family: shellRoot.uiFont
                        font.pixelSize: 12
                        font.weight: Font.SemiBold
                    }
                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        text: shellRoot.activePlayer ? (shellRoot.activePlayer.trackArtist || "Media Player") : "Arcade Candy"
                        color: shellRoot.themeTextMuted
                        font.family: shellRoot.uiFont
                        font.pixelSize: 11
                    }
                    Row {
                        visible: Boolean(shellRoot.activePlayer)
                        spacing: 10
                        MouseArea {
                            width: 24; height: 24; cursorShape: Qt.PointingHandCursor
                            onClicked: if (shellRoot.activePlayer) shellRoot.activePlayer.previous()
                            VectorIcon { anchors.centerIn: parent; iconSize: 14; svgPath: "M19 20 L9 12 L19 4 Z M5 19 L5 5" }
                        }
                        MouseArea {
                            width: 26; height: 26; cursorShape: Qt.PointingHandCursor
                            onClicked: if (shellRoot.activePlayer) shellRoot.activePlayer.togglePlaying()
                            VectorIcon { anchors.centerIn: parent; iconSize: 15; svgPath: (shellRoot.activePlayer && shellRoot.activePlayer.isPlaying) ? "M6 4 L10 4 L10 20 L6 20 Z M14 4 L18 4 L18 20 L14 20 Z" : "M5 3 L19 12 L5 21 Z" }
                        }
                        MouseArea {
                            width: 24; height: 24; cursorShape: Qt.PointingHandCursor
                            onClicked: if (shellRoot.activePlayer) shellRoot.activePlayer.next()
                            VectorIcon { anchors.centerIn: parent; iconSize: 14; svgPath: "M5 4 L15 12 L5 20 Z M19 5 L19 19" }
                        }
                    }
                }
            }
        }
    }
}

