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
    property bool readyToLaunch: false
    property string pendingPassword: ""

    Process {
        id: powerProc
    }

    Connections {
        target: Greetd

        function onAuthMessage(message, error, responseRequired, echoResponse) {
            if (error && message && message.length > 0) {
                root.errorText = message;
            }
            if (responseRequired) {
                if (root.authenticating) {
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
            root.readyToLaunch = true;
            launchFade.start();
        }

        function onAuthFailure(message) {
            Greetd.cancelSession();
            root.authenticating = false;
            root.awaitingResponse = false;
            root.readyToLaunch = false;
            root.pendingPassword = "";
            root.errorText = message && message.length > 0 ? message : "Incorrect password";
            shakeAnim.start();
        }

        function onError(error) {
            Greetd.cancelSession();
            root.authenticating = false;
            root.awaitingResponse = false;
            root.readyToLaunch = false;
            root.pendingPassword = "";
            root.errorText = error && error.length > 0 ? error : "Login error";
            shakeAnim.start();
        }
    }

    function submitLogin(password) {
        if (root.authenticating) return;
        const user = root.selectedUser.trim();
        if (user.length === 0) {
            root.errorText = "Enter a username";
            shakeAnim.start();
            return;
        }
        if (password.length === 0 && user !== "arcade") {
            root.errorText = "Please enter your password";
            shakeAnim.start();
            return;
        }
        root.errorText = "";
        root.authenticating = true;
        root.pendingPassword = password;
        if (root.readyToLaunch) {
            launchFade.start();
        } else if (root.awaitingResponse) {
            Greetd.respond(password);
            root.pendingPassword = "";
            root.awaitingResponse = false;
        } else {
            Greetd.createSession(user);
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

            // Fullscreen blurred wallpaper (macOS Sonoma / Caelestia style)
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
                    blur: 0.55
                    blurMax: 36
                    autoPaddingEnabled: false
                }

                // Subtle top-to-bottom gradient scrim for crisp typography contrast
                Rectangle {
                    anchors.fill: parent
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: "#4405070D" }
                        GradientStop { position: 0.5; color: "#2205070D" }
                        GradientStop { position: 1.0; color: "#7705070D" }
                    }
                }
            }

            // Large Apple-style lockscreen clock at top
            Column {
                anchors.top: parent.top
                anchors.topMargin: 76
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 2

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
                    color: "#E2E8F0"
                    font.family: "Noto Sans"
                    font.pixelSize: 20
                    font.weight: Font.Medium
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Qt.formatTime(parent.now, "HH:mm")
                    color: "#FFFFFF"
                    font.family: "Noto Sans"
                    font.pixelSize: 96
                    font.weight: Font.DemiBold
                }
            }

            // macOS-style bottom-center user avatar + pill input (no boxy card)
            ColumnLayout {
                id: loginCluster
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 84
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 12
                opacity: 0

                NumberAnimation on opacity {
                    from: 0; to: 1; duration: 380
                    easing.type: Easing.OutCubic
                    running: true
                }

                SequentialAnimation {
                    id: shakeAnim
                    NumberAnimation { target: loginCluster; property: "anchors.horizontalCenterOffset"; to: -10; duration: 50 }
                    NumberAnimation { target: loginCluster; property: "anchors.horizontalCenterOffset"; to: 10; duration: 50 }
                    NumberAnimation { target: loginCluster; property: "anchors.horizontalCenterOffset"; to: -6; duration: 50 }
                    NumberAnimation { target: loginCluster; property: "anchors.horizontalCenterOffset"; to: 0; duration: 50 }
                }

                // Circular avatar with frosted glass ring
                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    width: 68
                    height: 68
                    radius: 34
                    color: "#28FFFFFF"
                    border.width: 1.5
                    border.color: "#44FFFFFF"

                    Image {
                        anchors.centerIn: parent
                        width: 42
                        height: 42
                        source: "file:///usr/share/calamares/branding/arcade/arcade-logo.png"
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                    }
                }

                // Username
                TextField {
                    id: userField
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: 200
                    Layout.preferredHeight: 30
                    text: root.selectedUser
                    horizontalAlignment: Text.AlignHCenter
                    color: "#FFFFFF"
                    font.family: "Noto Sans"
                    font.pixelSize: 16
                    font.weight: Font.DemiBold
                    onTextChanged: root.selectedUser = text
                    background: Rectangle {
                        radius: 15
                        color: userField.activeFocus ? "#22FFFFFF" : "transparent"
                        border.width: userField.activeFocus ? 1 : 0
                        border.color: "#55FFFFFF"
                    }
                }

                // Frosted pill password bar
                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: 256
                    Layout.preferredHeight: 38
                    radius: 19
                    color: "#2EFFFFFF"
                    border.width: 1
                    border.color: passField.activeFocus ? "#77FFFFFF" : "#38FFFFFF"

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 16
                        anchors.rightMargin: 5
                        spacing: 4

                        TextField {
                            id: passField
                            Layout.fillWidth: true
                            echoMode: TextInput.Password
                            placeholderText: "Enter Password"
                            placeholderTextColor: "#B0CBD5E1"
                            color: "#FFFFFF"
                            font.family: "Noto Sans"
                            font.pixelSize: 13
                            focus: true
                            background: Item {}
                            Keys.onReturnPressed: root.submitLogin(passField.text)
                            Keys.onEnterPressed: root.submitLogin(passField.text)
                        }

                        Rectangle {
                            width: 28
                            height: 28
                            radius: 14
                            color: submitMouse.containsMouse ? "#FFFFFFFF" : "#CCFFFFFF"

                            Text {
                                anchors.centerIn: parent
                                text: root.authenticating ? "…" : "→"
                                color: "#0B0E14"
                                font.pixelSize: 14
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

                // Subtle hint / error text
                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: root.errorText.length > 0 ? root.errorText : "Press Enter to unlock  ·  Arcade Crystal"
                    color: root.errorText.length > 0 ? "#FF5C7C" : "#B0E2E8F0"
                    font.family: "Noto Sans"
                    font.pixelSize: 12
                }
            }

            // Minimal bottom-right power controls
            Row {
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 28
                anchors.right: parent.right
                anchors.rightMargin: 32
                spacing: 10

                Repeater {
                    model: [
                        { label: "Restart", cmd: ["systemctl", "reboot"] },
                        { label: "Shut Down", cmd: ["systemctl", "poweroff"] }
                    ]

                    delegate: Rectangle {
                        required property var modelData
                        width: btnLabel.implicitWidth + 24
                        height: 30
                        radius: 15
                        color: btnMouse.containsMouse ? "#30FFFFFF" : "#1AFFFFFF"
                        border.width: 1
                        border.color: "#28FFFFFF"

                        Text {
                            id: btnLabel
                            anchors.centerIn: parent
                            text: modelData.label
                            color: "#F1F5F9"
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
                    script: Greetd.launch(["arcade-session"])
                }
            }
        }
    }
}
