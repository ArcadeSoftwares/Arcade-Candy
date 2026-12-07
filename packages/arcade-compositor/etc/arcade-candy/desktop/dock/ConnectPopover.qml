import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import "../components"

// Dock Popover Menu for Arcade Connect (macOS-style anchored card with pointer)
PanelWindow {
    required property var shellRoot
    required property var targetScreen
    required property bool isPrimary
    visible: isPrimary && (popCard.opacity > 0.01)
    screen: targetScreen
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: shellRoot.connectMenuOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors { bottom: true }
    margins.bottom: shellRoot.dockIconSize + 36
    implicitWidth: 288
    implicitHeight: popBody.height + 28

    Item {
        id: popCard
        anchors.fill: parent
        property bool _entered: false
        Component.onCompleted: Qt.callLater(function() { _entered = true; })
        readonly property bool isOpen: shellRoot.connectMenuOpen && _entered

        opacity: isOpen ? 1.0 : 0.0
        scale: isOpen ? 1.0 : 0.92
        transform: Translate {
            y: popCard.isOpen ? 0 : 12
            Behavior on y { NumberAnimation { duration: 240; easing.type: Easing.OutQuint } }
        }
        Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: 240; easing.type: Easing.OutQuint } }

        focus: shellRoot.connectMenuOpen
        Keys.onEscapePressed: shellRoot.connectMenuOpen = false

        // Bottom pointer triangle pointing down at the dock icon
        Shape {
            anchors.top: popBody.bottom
            anchors.topMargin: -1
            anchors.horizontalCenter: popBody.horizontalCenter
            width: 20
            height: 10
            antialiasing: true

            ShapePath {
                strokeWidth: 1
                strokeColor: shellRoot.themeRim
                fillColor: shellRoot.themeSurfaceSolid
                PathSvg { path: "M 0 0 L 10 10 L 20 0" }
            }
        }

        Rectangle {
            id: popBody
            anchors.top: parent.top
            anchors.topMargin: 6
            anchors.horizontalCenter: parent.horizontalCenter
            width: 268
            height: popCol.implicitHeight + 24
            radius: 22
            color: shellRoot.themeSurfaceSolid
            border.width: 1
            border.color: shellRoot.themeRim
            antialiasing: true

            MouseArea {
                anchors.fill: parent
                onPressed: mouse => mouse.accepted = true
            }

            Column {
                id: popCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 12
                spacing: 6

                // Header: Icon + Title + Subtitle
                Row {
                    width: parent.width
                    spacing: 12
                    topPadding: 2
                    bottomPadding: 4

                    Rectangle {
                        width: 44
                        height: 44
                        radius: 12
                        color: shellRoot.themePillBg
                        border.width: 1
                        border.color: shellRoot.themeRim
                        anchors.verticalCenter: parent.verticalCenter

                        Image {
                            anchors.centerIn: parent
                            width: 34
                            height: 34
                            source: "file://" + shellRoot.themedIconPath("/usr/share/icons/ArcadeCandy/dark/Connect.png")
                            sourceSize.width: 68
                            sourceSize.height: 68
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                        }
                    }

                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2

                        Text {
                            text: "Arcade Connect"
                            color: shellRoot.themeTextPrimary
                            font.family: shellRoot.uiFont
                            font.pixelSize: 15
                            font.weight: Font.Bold
                        }

                        Text {
                            text: "Find \u00B7 Control \u00B7 Share"
                            color: shellRoot.themeTextMuted
                            font.family: shellRoot.uiFont
                            font.pixelSize: 11
                            font.weight: Font.Medium
                        }
                    }
                }

                Rectangle { width: parent.width; height: 1; color: shellRoot.themeRim }

                // Highlighted Search Pill
                Rectangle {
                    width: parent.width
                    height: 36
                    radius: 12
                    color: searchPillM.containsMouse ? shellRoot.themeAccent : shellRoot.themeAccentSoft
                    border.width: 1
                    border.color: shellRoot.themeAccent
                    Behavior on color { ColorAnimation { duration: 140; easing.type: Easing.OutCubic } }

                    Row {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 10

                        VectorIcon {
                            anchors.verticalCenter: parent.verticalCenter
                            iconSize: 14
                            strokeColor: searchPillM.containsMouse ? "#FFFFFF" : shellRoot.themeTextPrimary
                            iconName: "search"
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 66
                            text: "Search..."
                            color: searchPillM.containsMouse ? "#FFFFFF" : shellRoot.themeTextPrimary
                            font.family: shellRoot.uiFont
                            font.pixelSize: 12
                            font.weight: Font.Medium
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Ctrl+F"
                            color: searchPillM.containsMouse ? "#D9FFFFFF" : shellRoot.themeTextMuted
                            font.family: shellRoot.uiFont
                            font.pixelSize: 11
                        }
                    }

                    MouseArea {
                        id: searchPillM
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            shellRoot.closeAllPopups();
                            shellRoot.toggleSpotlight();
                        }
                    }
                }

                // Action Items
                Repeater {
                    model: [
                        { isSep: false, label: "Connect to PC", icon: "display", shortcut: "Ctrl+K", action: "open" },
                        { isSep: false, label: "Transfer Files", icon: "folder", shortcut: "Ctrl+T", action: "files" },
                        { isSep: false, label: "Settings", icon: "settings", shortcut: "Ctrl+,", action: "settings" },
                        { isSep: true },
                        { isSep: false, label: "About Arcade Connect", icon: "about", shortcut: "", action: "open" },
                        { isSep: true },
                        { isSep: false, label: "Quit", icon: "power", shortcut: "Ctrl+Q", action: "quit", danger: true }
                    ]

                    delegate: Item {
                        required property var modelData
                        width: popCol.width
                        height: modelData.isSep ? 7 : 34

                        Rectangle {
                            visible: modelData.isSep
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.right: parent.right
                            height: 1
                            color: shellRoot.themeRim
                        }

                        Rectangle {
                            visible: !modelData.isSep
                            anchors.fill: parent
                            radius: 10
                            color: rowM.containsMouse ? (modelData.danger ? "#4D991B1B" : shellRoot.themePillHover) : "transparent"
                            Behavior on color { ColorAnimation { duration: 130; easing.type: Easing.OutCubic } }

                            Row {
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.left: parent.left
                                anchors.leftMargin: 10
                                anchors.right: shortcutLbl.left
                                anchors.rightMargin: 8
                                spacing: 10

                                VectorIcon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    iconSize: 15
                                    strokeColor: modelData.danger && rowM.containsMouse ? "#FCA5A5" : shellRoot.themeTextPrimary
                                    iconName: modelData.icon || ""
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: modelData.label || ""
                                    color: modelData.danger && rowM.containsMouse ? "#FCA5A5" : shellRoot.themeTextPrimary
                                    font.family: shellRoot.uiFont
                                    font.pixelSize: 12
                                    font.weight: Font.Medium
                                }
                            }

                            Text {
                                id: shortcutLbl
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.right: parent.right
                                anchors.rightMargin: 10
                                text: modelData.shortcut || ""
                                color: shellRoot.themeTextMuted
                                font.family: shellRoot.uiFont
                                font.pixelSize: 11
                            }

                            MouseArea {
                                id: rowM
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    const act = modelData.action;
                                    shellRoot.closeAllPopups();
                                    if (act === "open") {
                                        Quickshell.execDetached(["arcade-connect"]);
                                    } else if (act === "files") {
                                        Quickshell.execDetached(["nautilus"]);
                                    } else if (act === "settings") {
                                        shellRoot.toggleSettings();
                                    } else if (act === "quit") {
                                        Quickshell.execDetached(["pkill", "-x", "arcade-connect"]);
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
