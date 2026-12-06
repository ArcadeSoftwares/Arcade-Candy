import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../components"

// 3. Liquid-Edge Left System Menu (expands flush from top bar with CornerFillet)
PanelWindow {
    required property var shellRoot
    required property var targetScreen
    required property bool isPrimary
    visible: isPrimary && systemMenuCard.opacity > 0.01
    screen: targetScreen
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; left: true }
    margins.top: 31
    margins.left: 8
    implicitWidth: 252
    implicitHeight: systemMenuCol.implicitHeight + 40

    Item {
        id: systemMenuCard
        anchors.fill: parent
        opacity: shellRoot.systemMenuOpen ? 1 : 0
        transform: Translate {
            y: shellRoot.systemMenuOpen ? 0 : -20
            Behavior on y { NumberAnimation { duration: 200; easing.type: Easing.InOutCubic } }
        }
        Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.InOutCubic } }

        // Concave liquid fillets merging menu into top bar and 8px left border
        CornerFillet {
            fillColor: shellRoot.themeSurfaceSolid
            anchors.top: parent.top
            anchors.left: menuBody.right
            filletSize: 18
            rotation: 0
        }
        CornerFillet {
            fillColor: shellRoot.themeSurfaceSolid
            anchors.top: menuBody.bottom
            anchors.left: menuBody.left
            filletSize: 18
            rotation: 0
        }

        Rectangle {
            id: menuBody
            anchors.top: parent.top
            anchors.left: parent.left
            width: 228
            height: systemMenuCol.implicitHeight + 24
            radius: 18
            color: shellRoot.themeSurfaceSolid

            // Flatten top & left edges so it merges seamlessly into top bar & left border
            Rectangle {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: 18
                color: shellRoot.themeSurfaceSolid
            }
            Rectangle {
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                width: 18
                color: shellRoot.themeSurfaceSolid
            }

            Column {
                id: systemMenuCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 10
                spacing: 4

                Repeater {
                    model: {
                        const items = [
                            { label: "Lock Screen", svg: "M 6 11 L 18 11 L 18 20 L 6 20 Z M 8 11 L 8 7 A 4 4 0 0 1 16 7 L 16 11", action: "lock", danger: false },
                            { label: "Change Session", svg: "M9 21 L5 21 A2 2 0 0 1 3 19 L3 5 A2 2 0 0 1 5 3 L9 3 M16 17 L21 12 L16 7 M21 12 L9 12", action: "session", danger: false }
                        ];
                        if (shellRoot.isLiveBoot)
                            items.push({ label: "Install Arcade OS", svg: "M12 3 L12 15 M7 10 L12 15 L17 10 M4 19 L20 19", action: "install", danger: false });
                        items.push({ label: "Restart", svg: "M23 4 L23 10 L17 10 M20.49 15 A9 9 0 1 1 18.37 5.64 L23 10", action: "reboot", danger: false });
                        items.push({ label: "Shut Down", svg: "M18.36 6.64 A9 9 0 1 1 5.64 6.64 M12 2 L12 12", action: "poweroff", danger: true });
                        return items;
                    }

                    delegate: Rectangle {
                        required property var modelData
                        width: systemMenuCol.width
                        height: 34
                        radius: 10
                        color: sysItemM.containsMouse ? (modelData.danger ? "#4D991B1B" : shellRoot.themePillHover) : "transparent"

                        Row {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.leftMargin: 10
                            spacing: 10

                            VectorIcon {
                                anchors.verticalCenter: parent.verticalCenter
                                iconSize: 15
                                strokeColor: modelData.danger && sysItemM.containsMouse ? "#FCA5A5" : shellRoot.themeTextPrimary
                                svgPath: modelData.svg
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: modelData.label
                                color: modelData.danger && sysItemM.containsMouse ? "#FCA5A5" : shellRoot.themeTextPrimary
                                font.family: shellRoot.uiFont
                                font.pixelSize: 12
                                font.weight: Font.Medium
                            }
                        }

                        MouseArea {
                            id: sysItemM
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (modelData.action === "wallpaper") {
                                    shellRoot.openWallpaperPicker();
                                    return;
                                }
                                if (modelData.action === "theme") {
                                    shellRoot.openThemePicker();
                                    return;
                                }
                                shellRoot.closeAllPopups();
                                if (modelData.action === "lock")
                                    shellRoot.triggerLock();
                                else if (modelData.action === "session")
                                    Quickshell.execDetached(["sh", "-c", "loginctl terminate-session \"${XDG_SESSION_ID}\" >/dev/null 2>&1 || pkill -TERM wayfire"]);
                                else if (modelData.action === "install")
                                    Quickshell.execDetached(["sh", "-c", "sudo --preserve-env=WAYLAND_DISPLAY,XDG_RUNTIME_DIR,QT_QPA_PLATFORM /usr/bin/calamares >/dev/null 2>&1 &"]);
                                else if (modelData.action === "reboot")
                                    Quickshell.execDetached(["systemctl", "reboot"]);
                                else if (modelData.action === "poweroff")
                                    Quickshell.execDetached(["systemctl", "poweroff"]);
                            }
                        }
                    }
                }
            }
        }
    }
}

