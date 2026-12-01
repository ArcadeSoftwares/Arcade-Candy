pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Greetd

ShellRoot {
    id: root

    property string selectedUser: "arcade"
    property string errorText: ""
    property bool authenticating: false
    property bool awaitingResponse: false
    property string pendingPassword: ""

    Process {
        id: powerProc
    }

    Connections {
        target: Greetd

        function onAuthMessage(message, error, responseRequired, echoResponse) {
            if (error && message.length > 0) {
                root.errorText = message;
            }
            if (responseRequired) {
                if (root.pendingPassword.length > 0 || root.authenticating) {
                    Greetd.respond(root.pendingPassword);
                    root.pendingPassword = "";
                    root.awaitingResponse = false;
                } else {
                    root.awaitingResponse = true;
                }
            }
        }

        function onReadyToLaunch() {
            root.errorText = "";
            launchFade.start();
        }

        function onAuthFailure(message) {
            root.authenticating = false;
            root.awaitingResponse = false;
            root.pendingPassword = "";
            root.errorText = message && message.length > 0 ? message : "Authentication failed";
            shakeAnim.start();
        }
    }

    function submitLogin(password) {
        if (root.authenticating) return;
        root.errorText = "";
        root.authenticating = true;
        root.pendingPassword = password;
        if (root.awaitingResponse) {
            Greetd.respond(password);
            root.pendingPassword = "";
            root.awaitingResponse = false;
        } else {
            Greetd.createSession(root.selectedUser);
        }
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win
            required property var modelData
            screen: modelData

            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            // Fullscreen blurred wallpaper (Apple / Caelestia Liquid Glass backdrop)
            Item {
                id: backdrop
                anchors.fill: parent
                opacity: 0

                NumberAnimation on opacity {
                    from: 0; to: 1; duration: 450
                    easing.type: Easing.OutCubic
                    running: true
                }

                Image {
                    id: wallpaper
                    anchors.fill: parent
                    source: "file:///usr/share/wallpapers/Arcade/contents/images/3840x2160.png"
                    fillMode: Image.PreserveAspectCrop
                    visible: false
                }

                MultiEffect {
                    anchors.fill: parent
                    source: wallpaper
                    blurEnabled: true
                    blur: 0.85
                    blurMax: 48
                    autoPaddingEnabled: false
                }

                Rectangle {
                    anchors.fill: parent
                    color: "#55080A10"
                }
            }

            // macOS-style top lockscreen clock
            Column {
                anchors.top: parent.top
                anchors.topMargin: 64
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 4

                property date now: new Date()
                Timer {
                    interval: 1000
                    running: true
                    repeat: true
                    onTriggered: parent.now = new Date()
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Qt.formatDate(parent.now, "dddd, MMMM d")
                    color: "#D8E0EA"
                    font.family: "Noto Sans"
                    font.pixelSize: 18
                    font.weight: Font.Medium
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Qt.formatTime(parent.now, "HH:mm")
                    color: "#F8FAFC"
                    font.family: "Noto Sans"
                    font.pixelSize: 64
                    font.weight: Font.Light
                }
            }

            // Center Liquid Glass login card
            Item {
                id: cardContainer
                width: 340
                height: 310
                anchors.centerIn: parent
                anchors.verticalCenterOffset: 24
                scale: 0.92
                opacity: 0

                ParallelAnimation {
                    running: true
                    NumberAnimation {
                        target: cardContainer; property: "scale"
                        from: 0.92; to: 1.0; duration: 380
                        easing.type: Easing.OutCubic
                    }
                    NumberAnimation {
                        target: cardContainer; property: "opacity"
                        from: 0; to: 1; duration: 320
                        easing.type: Easing.OutCubic
                    }
                }

                SequentialAnimation {
                    id: shakeAnim
                    NumberAnimation { target: cardContainer; property: "anchors.horizontalCenterOffset"; to: -10; duration: 55 }
                    NumberAnimation { target: cardContainer; property: "anchors.horizontalCenterOffset"; to: 10; duration: 55 }
                    NumberAnimation { target: cardContainer; property: "anchors.horizontalCenterOffset"; to: -6; duration: 55 }
                    NumberAnimation { target: cardContainer; property: "anchors.horizontalCenterOffset"; to: 0; duration: 55 }
                }

                Rectangle {
                    id: glassCard
                    anchors.fill: parent
                    radius: 26
                    color: "#A812141E"
                    border.width: 1
                    border.color: "#30FFFFFF"

                    layer.enabled: true
                    layer.effect: MultiEffect {
                        shadowEnabled: true
                        blurMax: 24
                        shadowColor: "#99000000"
                    }
                }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 28
                    spacing: 14

                    // User avatar circle
                    Rectangle {
                        Layout.alignment: Qt.AlignHCenter
                        width: 76
                        height: 76
                        radius: 38
                        color: "#1FFFFFFF"
                        border.width: 1
                        border.color: "#38FFFFFF"

                        Image {
                            anchors.centerIn: parent
                            width: 48
                            height: 48
                            source: "file:///usr/share/calamares/branding/arcade/arcade-logo.png"
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                        }
                    }

                    // Username field
                    TextField {
                        id: userField
                        Layout.fillWidth: true
                        Layout.preferredHeight: 38
                        text: root.selectedUser
                        horizontalAlignment: Text.AlignHCenter
                        color: "#F8FAFC"
                        font.family: "Noto Sans"
                        font.pixelSize: 15
                        font.weight: Font.DemiBold
                        onTextChanged: root.selectedUser = text
                        background: Rectangle {
                            radius: 19
                            color: userField.activeFocus ? "#22FFFFFF" : "transparent"
                            border.width: userField.activeFocus ? 1 : 0
                            border.color: "#00E5FF"
                        }
                    }

                    // Pill password input + submit arrow
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 42
                        radius: 21
                        color: "#1CFFFFFF"
                        border.width: 1
                        border.color: passField.activeFocus ? "#00E5FF" : "#2CFFFFFF"

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 16
                            anchors.rightMargin: 6
                            spacing: 6

                            TextField {
                                id: passField
                                Layout.fillWidth: true
                                echoMode: TextInput.Password
                                placeholderText: "Enter Password (or Enter)"
                                placeholderTextColor: "#889CA3AF"
                                color: "#FFFFFF"
                                font.family: "Noto Sans"
                                font.pixelSize: 13
                                focus: true
                                background: Item {}
                                Keys.onReturnPressed: root.submitLogin(passField.text)
                                Keys.onEnterPressed: root.submitLogin(passField.text)
                            }

                            Rectangle {
                                width: 30
                                height: 30
                                radius: 15
                                color: submitMouse.containsMouse ? "#FFFFFF" : "#DDF5F7FA"

                                Text {
                                    anchors.centerIn: parent
                                    text: root.authenticating ? "…" : "→"
                                    color: "#0A0C12"
                                    font.pixelSize: 15
                                    font.bold: true
                                }

                                MouseArea {
                                    id: submitMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.submitLogin(passField.text)
                                }
                            }
                        }
                    }

                    // Error / session label
                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: root.errorText.length > 0 ? root.errorText : "Arcade Crystal  ·  Hyprland"
                        color: root.errorText.length > 0 ? "#FF2D55" : "#9CA3AF"
                        font.family: "Noto Sans"
                        font.pixelSize: 12
                    }
                }
            }

            // Bottom power controls
            Row {
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 32
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 12

                Repeater {
                    model: [
                        { label: "Restart", cmd: ["systemctl", "reboot"] },
                        { label: "Shut Down", cmd: ["systemctl", "poweroff"] }
                    ]

                    delegate: Rectangle {
                        required property var modelData
                        width: btnLabel.implicitWidth + 28
                        height: 34
                        radius: 17
                        color: btnMouse.containsMouse ? "#28FFFFFF" : "#16FFFFFF"
                        border.width: 1
                        border.color: "#28FFFFFF"

                        Text {
                            id: btnLabel
                            anchors.centerIn: parent
                            text: modelData.label
                            color: "#E5E7EB"
                            font.family: "Noto Sans"
                            font.pixelSize: 12
                            font.weight: Font.Medium
                        }

                        MouseArea {
                            id: btnMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                powerProc.command = modelData.cmd;
                                powerProc.running = true;
                            }
                        }
                    }
                }
            }

            SequentialAnimation {
                id: launchFade
                NumberAnimation {
                    target: win
                    property: "opacity"
                    to: 0
                    duration: 220
                    easing.type: Easing.OutCubic
                }
                ScriptAction {
                    script: {
                        Greetd.launch(["sh", "-c", "exec /usr/bin/start-hyprland -- --config /etc/xdg/hypr/hyprland.lua >/tmp/arcade-hyprland.log 2>&1"]);
                        Qt.quit();
                    }
                }
            }
        }
    }
}
