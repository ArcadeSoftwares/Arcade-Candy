pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pam

ShellRoot {
    id: root

    readonly property string username: Quickshell.env("USER") || ""
    property bool unlocking: false
    property string statusText: "Arcade Crystal is locked"
    property string pendingPassword: ""
    property var primaryPasswordField: null

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    PamContext {
        id: pam
        user: root.username
        config: "arcade-lock"
    }

    Timer {
        id: unlockTimer
        interval: 300
        onTriggered: {
            lock.locked = false;
            root.unlocking = false;
            root.statusText = "Arcade Crystal is locked";
        }
    }

    WlSessionLock {
        id: lock
        locked: false

        surface: Component {
            WlSessionLockSurface {
                id: lockSurface
                color: "#CAD0DE"

                Item {
                    id: scene
                    anchors.fill: parent
                    property real panelOpacity: 0
                    property real panelScale: 0.96

                    Component.onCompleted: lockIn.start()

                    Connections {
                        target: root
                        function onUnlockingChanged() {
                            if (root.unlocking) {
                                scene.panelOpacity = 0;
                                scene.panelScale = 0.96;
                            }
                        }
                    }

                    Behavior on panelOpacity {
                        NumberAnimation { duration: 300; easing.type: Easing.InOutCubic }
                    }

                    ParallelAnimation {
                        id: lockIn
                        NumberAnimation {
                            target: scene
                            property: "panelOpacity"
                            from: 0
                            to: 1
                            duration: 360
                            easing.type: Easing.OutCubic
                        }
                        NumberAnimation {
                            target: scene
                            property: "panelScale"
                            from: 0.96
                            to: 1
                            duration: 420
                            easing.type: Easing.OutCubic
                        }
                    }

                    Image {
                        id: wallpaper
                        anchors.fill: parent
                        source: "file:///usr/share/wallpapers/Arcade/contents/images/3840x2160.png"
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        opacity: status === Image.Ready ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: 220 } }
                    }

                    MultiEffect {
                        anchors.fill: wallpaper
                        source: wallpaper
                        autoPaddingEnabled: false
                        blurEnabled: true
                        blurMax: 32
                        blur: root.unlocking ? 0 : 0.34
                        brightness: root.unlocking ? 0 : -0.06
                        Behavior on blur { NumberAnimation { duration: 300; easing.type: Easing.InOutCubic } }
                        Behavior on brightness { NumberAnimation { duration: 300; easing.type: Easing.InOutCubic } }
                    }

                    Rectangle {
                        anchors.fill: parent
                        color: "#180E1728"
                    }

                    Rectangle {
                        id: panel
                        anchors.centerIn: parent
                        width: Math.min(430, parent.width - 40)
                        height: 350
                        radius: 32
                        scale: scene.panelScale
                        opacity: scene.panelOpacity
                        color: "#EAF5F3F7"
                        border.width: 1
                        border.color: "#DFFFFFFF"

                        Behavior on scale {
                            NumberAnimation { duration: 300; easing.type: Easing.OutCubic }
                        }

                        Column {
                            anchors.fill: parent
                            anchors.margins: 30
                            spacing: 12

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: Qt.formatTime(clock.date, "hh:mm AP")
                                color: "#24334F"
                                font.family: "Noto Sans"
                                font.pixelSize: 52
                                font.weight: Font.Bold
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: Qt.formatDate(clock.date, "dddd • dd MMMM").toUpperCase()
                                color: "#536078"
                                font.family: "Noto Sans"
                                font.pixelSize: 12
                                font.weight: Font.DemiBold
                                font.letterSpacing: 1
                            }

                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: 68
                                height: 68
                                radius: 34
                                color: "#CFD8EF"
                                Text {
                                    anchors.centerIn: parent
                                    text: root.username.length ? root.username.charAt(0).toUpperCase() : "?"
                                    color: "#465574"
                                    font.pixelSize: 30
                                    font.weight: Font.DemiBold
                                }
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: root.username
                                color: "#30394B"
                                font.family: "Noto Sans"
                                font.pixelSize: 16
                                font.weight: Font.DemiBold
                            }

                            TextField {
                                id: passwordField
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: parent.width
                                height: 46
                                echoMode: TextInput.Password
                                placeholderText: "Enter your password"
                                enabled: !pam.active && !root.unlocking
                                horizontalAlignment: Text.AlignHCenter
                                color: "#253047"
                                selectionColor: "#4A7BD0"
                                onAccepted: {
                                    if (text.length === 0 || pam.active || root.unlocking)
                                        return;
                                    root.pendingPassword = text;
                                    root.statusText = "Checking password…";
                                    pam.start();
                                }
                                background: Rectangle {
                                    radius: 23
                                    color: "#DFFFFFFF"
                                    border.width: passwordField.activeFocus ? 2 : 1
                                    border.color: passwordField.activeFocus ? "#4A7BD0" : "#C5CBD5"
                                }
                                Component.onCompleted: {
                                    if (lockSurface.screen === Quickshell.screens[0]) {
                                        root.primaryPasswordField = passwordField;
                                        forceActiveFocus();
                                    }
                                }
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: root.statusText
                                color: pam.messageIsError ? "#B42335" : "#687386"
                                font.family: "Noto Sans"
                                font.pixelSize: 12
                            }
                        }
                    }
                }
            }
        }
    }

    IpcHandler {
        target: "arcade-lock"
        function activate(): void {
            if (lock.locked)
                return;
            root.unlocking = false;
            root.statusText = "Arcade Crystal is locked";
            lock.locked = true;
        }
    }

    Connections {
        target: pam

        function onPamMessage() {
            if (pam.responseRequired)
                pam.respond(root.pendingPassword);
        }

        function onCompleted(result) {
            root.pendingPassword = "";
            if (root.primaryPasswordField)
                root.primaryPasswordField.clear();
            if (result === PamResult.Success) {
                root.unlocking = true;
                root.statusText = "Unlocking…";
                unlockTimer.restart();
            } else {
                root.statusText = "Incorrect password. Try again.";
                if (root.primaryPasswordField)
                    root.primaryPasswordField.forceActiveFocus();
            }
        }
    }
}
