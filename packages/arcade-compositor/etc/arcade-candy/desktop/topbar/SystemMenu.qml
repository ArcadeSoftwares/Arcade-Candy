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
    visible: isPrimary && (systemMenuCard.opacity > 0.01 || menuBody.height > 1)
    screen: targetScreen
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: shellRoot.systemMenuOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; left: true }
    margins.top: 31
    margins.left: 8
    implicitWidth: 254
    implicitHeight: systemMenuCard.targetHeight + 24

    Item {
        id: systemMenuCard
        anchors.fill: parent
        property bool _entered: false
        Component.onCompleted: Qt.callLater(function() { _entered = true; })
        readonly property bool isOpen: shellRoot.systemMenuOpen && _entered
        readonly property int targetHeight: systemMenuCol.implicitHeight + 20
        readonly property real edgeFactor: Math.max(0.0, Math.min(1.0, menuBody.height / 24.0))
        opacity: isOpen ? 1.0 : 0.0
        Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

        focus: shellRoot.systemMenuOpen
        Keys.onEscapePressed: shellRoot.systemMenuOpen = false

        // Concave liquid fillets merging expanding menu into top bar and 8px left border
        CornerFillet {
            fillColor: shellRoot.themeSurfaceSolid
            anchors.top: parent.top
            anchors.left: menuBody.right
            filletSize: 18
            rotation: 0
            opacity: systemMenuCard.edgeFactor
        }
        CornerFillet {
            fillColor: shellRoot.themeSurfaceSolid
            anchors.top: menuBody.bottom
            anchors.left: menuBody.left
            filletSize: 18
            rotation: 0
            opacity: systemMenuCard.edgeFactor
        }

        Rectangle {
            id: menuBody
            anchors.top: parent.top
            anchors.left: parent.left
            width: systemMenuCard.isOpen ? 232 : 148
            height: systemMenuCard.isOpen ? systemMenuCard.targetHeight : 0
            radius: 18
            color: shellRoot.themeSurfaceSolid
            clip: true

            Behavior on width { NumberAnimation { duration: 300; easing.type: Easing.OutQuint } }
            Behavior on height { NumberAnimation { duration: 300; easing.type: Easing.OutQuint } }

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

            // Swallow clicks inside menu body
            MouseArea {
                anchors.fill: parent
                onPressed: mouse => mouse.accepted = true
            }

            Column {
                id: systemMenuCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 10
                spacing: 3

                Repeater {
                    model: {
                        const items = [
                            { isSep: false, label: "About This Linux", iconName: "about", svg: "M12 2 A10 10 0 1 0 12 22 A10 10 0 1 0 12 2 Z M12 16 L12 12 M12 8 L12.01 8", action: "settings:about", danger: false },
                            { isSep: true },
                            { isSep: false, label: "System Settings...", iconName: "settings", svg: "M12 15 A3 3 0 1 0 12 9 A3 3 0 1 0 12 15 M19.4 15 A1.65 1.65 0 0 0 19.73 16.82 L19.79 16.88 A2 2 0 1 1 16.96 19.71 L16.9 19.65 A1.65 1.65 0 0 0 15.08 19.32 A1.65 1.65 0 0 0 14.08 20.82 L14.08 21 A2 2 0 1 1 10.08 21 L10.08 20.91 A1.65 1.65 0 0 0 9 19.4 A1.65 1.65 0 0 0 7.18 19.73 L7.12 19.79 A2 2 0 1 1 4.29 16.96 L4.35 16.9 A1.65 1.65 0 0 0 4.68 15.08 A1.65 1.65 0 0 0 3.18 14.08 L3 14.08 A2 2 0 1 1 3 10.08 L3.09 10.08 A1.65 1.65 0 0 0 4.6 9 A1.65 1.65 0 0 0 4.27 7.18 L4.21 7.12 A2 2 0 1 1 7.04 4.29 L7.1 4.35 A1.65 1.65 0 0 0 8.92 4.68 A1.65 1.65 0 0 0 9.92 3.18 L9.92 3 A2 2 0 1 1 13.92 3 L13.92 3.09 A1.65 1.65 0 0 0 15 4.6 A1.65 1.65 0 0 0 16.82 4.27 L16.88 4.21 A2 2 0 1 1 19.71 7.04 L19.65 7.1 A1.65 1.65 0 0 0 19.32 8.92 A1.65 1.65 0 0 0 20.82 9.92 L21 9.92 A2 2 0 1 1 21 13.92 L20.91 13.92 A1.65 1.65 0 0 0 19.4 15 Z", action: "settings", danger: false }
                        ];
                        if (shellRoot.isLiveBoot)
                            items.push({ isSep: false, label: "Install Arcade OS...", iconName: "install", svg: "M12 3 L12 15 M7 10 L12 15 L17 10 M4 19 L20 19", action: "install", danger: false });
                        items.push({ isSep: true });
                        items.push({ isSep: false, label: "Sleep", iconName: "sleep", svg: "M21 12.79 A9 9 0 1 1 11.21 3 A7 7 0 0 0 21 12.79 Z", action: "sleep", danger: false });
                        items.push({ isSep: false, label: "Restart...", iconName: "restart", svg: "M23 4 L23 10 L17 10 M20.49 15 A9 9 0 1 1 18.37 5.64 L23 10", action: "reboot", danger: false });
                        items.push({ isSep: false, label: "Shut Down...", iconName: "power", svg: "M18.36 6.64 A9 9 0 1 1 5.64 6.64 M12 2 L12 12", action: "poweroff", danger: true });
                        items.push({ isSep: true });
                        items.push({ isSep: false, label: "Lock Screen", iconName: "lock", svg: "M6 11 L18 11 L18 20 L6 20 Z M8 11 L8 7 A4 4 0 0 1 16 7 L16 11", action: "lock", danger: false });
                        items.push({ isSep: false, label: "Log Out...", iconName: "logout", svg: "M9 21 L5 21 A2 2 0 0 1 3 19 L3 5 A2 2 0 0 1 5 3 L9 3 M16 17 L21 12 L16 7 M21 12 L9 12", action: "session", danger: false });
                        return items;
                    }

                    delegate: Item {
                        required property var modelData
                        width: systemMenuCol.width
                        height: modelData.isSep ? 9 : 32

                        Rectangle {
                            visible: modelData.isSep
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.leftMargin: 8
                            anchors.rightMargin: 8
                            height: 1
                            color: shellRoot.themeRim
                        }

                        Rectangle {
                            visible: !modelData.isSep
                            anchors.fill: parent
                            radius: 10
                            color: sysItemM.containsMouse ? (modelData.danger ? "#4D991B1B" : shellRoot.themePillHover) : "transparent"
                            Behavior on color { ColorAnimation { duration: 130; easing.type: Easing.OutCubic } }

                            Row {
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.left: parent.left
                                anchors.leftMargin: 10
                                spacing: 10

                                VectorIcon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    iconSize: 15
                                    strokeColor: modelData.danger && sysItemM.containsMouse ? "#FCA5A5" : shellRoot.themeTextPrimary
                                    iconName: modelData.iconName || ""
                                    svgPath: modelData.svg || ""
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: modelData.label || ""
                                    color: modelData.danger && sysItemM.containsMouse ? "#FCA5A5" : shellRoot.themeTextPrimary
                                    font.family: shellRoot.uiFont
                                    font.pixelSize: 12.5
                                    font.weight: Font.Medium
                                }
                            }

                            MouseArea {
                                id: sysItemM
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    shellRoot.closeAllPopups();
                                    shellRoot.executeLauncherItem({ isCommand: true, action: modelData.action });
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
