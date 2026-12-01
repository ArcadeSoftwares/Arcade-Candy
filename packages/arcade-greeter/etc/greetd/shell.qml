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

    // This account may sign in with an empty password.
    readonly property string passwordlessUser: "arcade"
    // First installed family wins, so the UI never falls back to a random font
    readonly property string uiFont: {
        const installed = Qt.fontFamilies();
        for (const f of ["SF Pro Display", "Inter", "Noto Sans"]) {
            if (installed.indexOf(f) >= 0)
                return f;
        }
        return "sans-serif";
    }

    property string selectedUser: "arcade"
    property string errorText: ""
    property string lastError: ""      // keeps the text alive while the error pill fades out
    property bool busy: false          // a login attempt is in flight (spinner)
    property bool launching: false     // login succeeded, UI is animating out
    property string pendingPassword: ""

    readonly property bool passwordless: selectedUser.trim() === passwordlessUser

    // Fired on every failed attempt so each screen can shake and clear its field.
    signal loginFailed()

    onErrorTextChanged: {
        if (errorText.length > 0)
            lastError = errorText;
    }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    Process {
        id: powerProc
    }

    // Let the Material/Caelestia unlock animation play before greetd hands over to the session.
    Timer {
        id: launchTimer
        interval: 560
        onTriggered: Greetd.launch(["arcade-session"])
    }

    function showError(text) {
        root.errorText = text;
        root.loginFailed();
    }

    function resetAttempt(text) {
        Greetd.cancelSession();
        launchTimer.stop();
        root.busy = false;
        root.launching = false;
        root.pendingPassword = "";
        root.showError(text);
    }

    function beginLaunch() {
        root.errorText = "";
        root.launching = true;
        launchTimer.restart();
    }

    // An empty password is allowed on purpose. For the passwordless account PAM
    // goes straight to readyToLaunch. For any other account PAM rejects the empty
    // password and the normal "Incorrect password" path runs.
    function submitLogin(password) {
        if (root.busy) return;
        const user = root.selectedUser.trim();
        if (user.length === 0) {
            root.showError("Enter a username");
            return;
        }
        root.errorText = "";
        root.busy = true;
        root.pendingPassword = password;
        Greetd.createSession(user);
    }

    Connections {
        target: Greetd

        function onAuthMessage(message, error, responseRequired, echoResponse) {
            if (error && message && message.length > 0)
                console.warn("greetd:", message);
            if (!responseRequired || !root.busy) return;
            Greetd.respond(root.pendingPassword);
            root.pendingPassword = "";
        }

        function onReadyToLaunch() {
            root.beginLaunch();
        }

        function onAuthFailure(message) {
            if (message && message.length > 0)
                console.warn("greetd auth failure:", message);
            root.resetAttempt("Incorrect password");
        }

        function onError(error) {
            if (error && error.length > 0)
                console.warn("greetd error:", error);
            root.resetAttempt("Something went wrong. Please try again.");
        }
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win
            required property var modelData

            // Only one screen takes input. The others show wallpaper and clock.
            readonly property bool isPrimary: modelData === Quickshell.screens[0]

            // Animation progress values (0 to 1). Everything on screen derives from these.
            property real wallP: 0
            property real badgeP: 0
            property real clockP: 0
            property real clusterP: 0
            property real launchP: root.launching ? 1 : 0

            NumberAnimation on wallP { from: 0; to: 1; duration: 900; easing.type: Easing.OutCubic }
            SequentialAnimation on badgeP {
                NumberAnimation { from: 0; to: 1; duration: 360; easing.type: Easing.OutBack; easing.overshoot: 1.4 }
                PauseAnimation { duration: 140 }
                NumberAnimation { from: 1; to: 0; duration: 240; easing.type: Easing.InCubic }
            }
            SequentialAnimation on clockP {
                PauseAnimation { duration: 340 }
                NumberAnimation { from: 0; to: 1; duration: 600; easing.type: Easing.OutCubic }
            }
            SequentialAnimation on clusterP {
                PauseAnimation { duration: 420 }
                NumberAnimation { from: 0; to: 1; duration: 620; easing.type: Easing.OutCubic }
            }
            Behavior on launchP {
                NumberAnimation { duration: 520; easing.type: Easing.InOutCubic }
            }

            screen: modelData
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: win.isPrimary ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            Component.onCompleted: {
                if (win.isPrimary)
                    passField.forceActiveFocus();
            }

            Connections {
                target: root

                function onLoginFailed() {
                    shakeAnim.restart();
                    passField.text = "";
                    if (win.isPrimary)
                        passField.forceActiveFocus();
                }
            }

            // Wallpaper materializes: blur, scale and tone settle together
            Item {
                id: backdrop
                anchors.fill: parent

                Rectangle {
                    anchors.fill: parent
                    color: "#0B0E14"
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
                    autoPaddingEnabled: false
                    blurEnabled: true
                    blurMax: 40
                    blur: 0.62 * win.wallP * (1 - win.launchP)
                    saturation: 0.12 * win.wallP
                    brightness: -0.05 * win.wallP
                    scale: 1.05 - 0.05 * win.wallP + 0.03 * win.launchP
                }

                // Soft scrim keeps the type readable on any wallpaper
                Rectangle {
                    anchors.fill: parent
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: "#40000000" }
                        GradientStop { position: 0.5; color: "#1F000000" }
                        GradientStop { position: 1.0; color: "#70000000" }
                    }
                }
            }

            // Caelestia + Material 3 rotating lock badge on BOTH open (badgeP) and close/unlock (launchP)
            Item {
                id: lockBadge
                readonly property real activeP: win.launchP > 0.01 ? Math.sin(win.launchP * Math.PI) : win.badgeP
                visible: win.isPrimary && (activeP > 0.01)
                anchors.centerIn: parent
                width: 132
                height: 132
                opacity: activeP
                scale: 0.45 + 0.55 * activeP
                rotation: win.launchP > 0.01 ? (360 + 180 * win.launchP) : (180 + 180 * win.badgeP)

                layer.enabled: true
                layer.effect: MultiEffect {
                    shadowEnabled: true
                    shadowColor: "#000000"
                    shadowOpacity: 0.32
                    shadowBlur: 0.9
                    shadowVerticalOffset: 8
                }

                Rectangle {
                    anchors.fill: parent
                    radius: 36
                    color: "#F2E9EFF8"
                    border.width: 1.5
                    border.color: "#CCA8C7FA"
                }

                // Padlock icon (arch + body + Material play/keyhole triangle)
                Item {
                    anchors.centerIn: parent
                    width: 64
                    height: 64

                    // Shackle
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 6
                        width: 28
                        height: 26
                        radius: 14
                        color: "transparent"
                        border.width: 6
                        border.color: "#1F2937"
                    }

                    // Lock body
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 22
                        width: 44
                        height: 34
                        radius: 11
                        color: "#1F2937"

                        // Inner Material accent triangle
                        Canvas {
                            anchors.centerIn: parent
                            width: 16
                            height: 16
                            onPaint: {
                                var ctx = getContext("2d");
                                ctx.clearRect(0, 0, width, height);
                                ctx.fillStyle = "#E9EFF8";
                                ctx.beginPath();
                                ctx.moveTo(4, 2);
                                ctx.lineTo(14, 8);
                                ctx.lineTo(4, 14);
                                ctx.closePath();
                                ctx.fill();
                            }
                        }
                    }
                }
            }

            // Lock screen clock
            Column {
                id: clockBlock
                anchors.top: parent.top
                anchors.topMargin: 72
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: -2
                opacity: win.clockP * (1 - win.launchP)
                transform: Translate { y: (1 - win.clockP) * -14 - win.launchP * 8 }

                layer.enabled: true
                layer.effect: MultiEffect {
                    shadowEnabled: true
                    shadowColor: "#000000"
                    shadowOpacity: 0.28
                    shadowBlur: 0.8
                    shadowVerticalOffset: 2
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Qt.formatDate(clock.date, "dddd, MMMM d")
                    color: "#D9FFFFFF"
                    font.family: root.uiFont
                    font.pixelSize: 22
                    font.weight: Font.DemiBold
                    font.letterSpacing: 0.3
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Qt.formatTime(clock.date, "HH:mm")
                    color: "#F5FFFFFF"
                    font.family: root.uiFont
                    font.pixelSize: 112
                    font.weight: Font.DemiBold
                    font.letterSpacing: -3
                    lineHeight: 0.92
                    lineHeightMode: Text.ProportionalHeight
                }
            }

            // Avatar, name, password pill and feedback line
            ColumnLayout {
                id: loginCluster
                visible: win.isPrimary
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.verticalCenter: parent.verticalCenter
                anchors.verticalCenterOffset: 110
                spacing: 14

                opacity: win.clusterP * (1 - win.launchP)
                scale: (0.96 + 0.04 * win.clusterP) * (1 - 0.05 * win.launchP)

                // Damped sine shake: starts and ends at exactly 0, so it never jumps
                property real shakeT: 1
                readonly property real shakeX: 20 * Math.exp(-4 * shakeT) * Math.sin(shakeT * 7 * Math.PI)
                transform: Translate {
                    x: loginCluster.shakeX
                    y: (1 - win.clusterP) * 20 - win.launchP * 8
                }

                NumberAnimation {
                    id: shakeAnim
                    target: loginCluster
                    property: "shakeT"
                    from: 0
                    to: 1
                    duration: 600
                }

                // Frosted glass avatar
                Item {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: 96
                    Layout.preferredHeight: 96

                    layer.enabled: true
                    layer.effect: MultiEffect {
                        shadowEnabled: true
                        shadowColor: "#000000"
                        shadowOpacity: 0.35
                        shadowBlur: 0.9
                        shadowVerticalOffset: 6
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: width / 2
                        border.width: 1
                        border.color: "#55FFFFFF"
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: "#42FFFFFF" }
                            GradientStop { position: 1.0; color: "#18FFFFFF" }
                        }
                    }

                    Image {
                        anchors.centerIn: parent
                        width: 52
                        height: 52
                        source: "file:///usr/share/calamares/branding/arcade/arcade-logo.png"
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                    }
                }

                // Username (editable, so other accounts can still sign in)
                TextField {
                    id: userField
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: 240
                    Layout.preferredHeight: 36
                    text: root.selectedUser
                    readOnly: root.busy
                    hoverEnabled: true
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    color: "#FFFFFF"
                    selectionColor: "#55FFFFFF"
                    selectedTextColor: "#FFFFFF"
                    font.family: root.uiFont
                    font.pixelSize: 22
                    font.weight: Font.DemiBold
                    font.letterSpacing: -0.2
                    KeyNavigation.tab: passField

                    onTextEdited: {
                        root.selectedUser = text;
                        root.errorText = "";
                    }
                    onAccepted: {
                        if (root.passwordless)
                            root.submitLogin(passField.text);
                        else
                            passField.forceActiveFocus();
                    }

                    background: Rectangle {
                        radius: height / 2
                        color: userField.activeFocus ? "#24FFFFFF" : (userField.hovered ? "#14FFFFFF" : "transparent")
                        Behavior on color { ColorAnimation { duration: 160 } }
                    }
                }

                // Frosted password pill
                Rectangle {
                    id: passPill
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: 280
                    Layout.preferredHeight: 44
                    radius: height / 2

                    readonly property bool hasError: root.errorText.length > 0

                    color: hasError ? "#40FF5C7C" : (passField.activeFocus ? "#3AFFFFFF" : "#2EFFFFFF")
                    border.width: 1
                    border.color: hasError ? "#CCFF6B81" : (passField.activeFocus ? "#88FFFFFF" : "#40FFFFFF")

                    Behavior on color { ColorAnimation { duration: 180 } }
                    Behavior on border.color { ColorAnimation { duration: 180 } }

                    // Focus ring
                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: -4
                        radius: parent.radius + 4
                        color: "transparent"
                        border.width: 3
                        border.color: passPill.hasError ? "#55FF5C7C" : "#2EFFFFFF"
                        opacity: passField.activeFocus ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 18
                        anchors.rightMargin: 6
                        spacing: 6

                        TextField {
                            id: passField
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            leftPadding: 0
                            echoMode: TextInput.Password
                            readOnly: root.busy
                            focus: win.isPrimary
                            placeholderText: root.passwordless ? "Press Enter to continue" : "Enter Password"
                            placeholderTextColor: "#B3FFFFFF"
                            color: "transparent"
                            cursorVisible: text.length === 0
                            selectionColor: "#55A8C7FA"
                            selectedTextColor: "transparent"
                            verticalAlignment: Text.AlignVCenter
                            font.family: root.uiFont
                            font.pixelSize: 15
                            font.letterSpacing: 0.2
                            background: Item {}
                            KeyNavigation.backtab: userField

                            onTextEdited: root.errorText = ""
                            onAccepted: root.submitLogin(passField.text)

                            // Material 3 Expressive geometric password shapes
                            Row {
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.left: parent.left
                                spacing: 7
                                visible: passField.text.length > 0

                                Repeater {
                                    model: Math.min(passField.text.length, 16)

                                    delegate: Item {
                                        required property int index
                                        width: 11
                                        height: 11
                                        scale: 0

                                        NumberAnimation on scale {
                                            from: 0; to: 1; duration: 180
                                            easing.type: Easing.OutBack; easing.overshoot: 1.5
                                            running: true
                                        }

                                        Rectangle {
                                            anchors.centerIn: parent
                                            width: (index % 4 === 2) ? 9 : 10
                                            height: (index % 4 === 2) ? 9 : 10
                                            radius: (index % 4 === 0) ? 5 : (index % 4 === 1 ? 3 : 2)
                                            rotation: (index % 4 === 2) ? 45 : 0
                                            color: (index % 2 === 0) ? "#F8FAFC" : "#A8C7FA"
                                        }
                                    }
                                }
                            }
                        }

                        // Material 3 tonal submit button
                        Rectangle {
                            id: submitBtn
                            Layout.preferredWidth: 32
                            Layout.preferredHeight: 32
                            Layout.alignment: Qt.AlignVCenter
                            radius: 16

                            readonly property bool armed: passField.text.length > 0 || root.passwordless

                            color: submitMouse.containsMouse ? "#C2DCFF" : "#A8C7FA"
                            opacity: (armed || root.busy) ? 1 : 0
                            scale: submitMouse.pressed ? 0.86 : ((armed || root.busy) ? 1 : 0.6)

                            Behavior on color { ColorAnimation { duration: 120 } }
                            Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                            Behavior on scale { SpringAnimation { spring: 5; damping: 0.55; epsilon: 0.001 } }

                            Canvas {
                                id: arrowIcon
                                anchors.centerIn: parent
                                width: 14
                                height: 14
                                opacity: root.busy ? 0 : 1
                                Behavior on opacity { NumberAnimation { duration: 140 } }
                                onPaint: {
                                    const ctx = getContext("2d");
                                    ctx.clearRect(0, 0, width, height);
                                    ctx.lineWidth = 2;
                                    ctx.lineCap = "round";
                                    ctx.lineJoin = "round";
                                    ctx.strokeStyle = "#0B0E14";
                                    ctx.beginPath();
                                    ctx.moveTo(2, 7);
                                    ctx.lineTo(12, 7);
                                    ctx.moveTo(8, 3);
                                    ctx.lineTo(12, 7);
                                    ctx.lineTo(8, 11);
                                    ctx.stroke();
                                }
                            }

                            Canvas {
                                id: spinner
                                anchors.centerIn: parent
                                width: 16
                                height: 16
                                opacity: root.busy ? 1 : 0
                                Behavior on opacity { NumberAnimation { duration: 140 } }
                                onPaint: {
                                    const ctx = getContext("2d");
                                    ctx.clearRect(0, 0, width, height);
                                    ctx.lineWidth = 2;
                                    ctx.lineCap = "round";
                                    ctx.strokeStyle = "#0B0E14";
                                    ctx.beginPath();
                                    ctx.arc(8, 8, 6, 0, Math.PI * 1.5);
                                    ctx.stroke();
                                }
                                RotationAnimator on rotation {
                                    from: 0
                                    to: 360
                                    duration: 800
                                    loops: Animation.Infinite
                                    running: root.busy
                                }
                            }

                            MouseArea {
                                id: submitMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                enabled: submitBtn.armed && !root.busy
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.submitLogin(passField.text)
                            }
                        }
                    }
                }

                // Feedback line: hint and error crossfade in a fixed slot so nothing jumps
                Item {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: 280
                    Layout.preferredHeight: 28

                    Text {
                        anchors.centerIn: parent
                        text: "Press Enter to unlock  ·  Arcade Crystal"
                        color: "#B3FFFFFF"
                        font.family: root.uiFont
                        font.pixelSize: 12
                        font.letterSpacing: 0.2
                        opacity: passPill.hasError ? 0 : 1
                        Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                    }

                    Rectangle {
                        id: errorPill
                        anchors.centerIn: parent
                        width: errorRow.implicitWidth + 24
                        height: 26
                        radius: 13
                        color: "#66000000"
                        border.width: 1
                        border.color: "#33FF6B81"
                        opacity: passPill.hasError ? 1 : 0

                        property real dy: passPill.hasError ? 0 : -6
                        transform: Translate { y: errorPill.dy }
                        Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                        Behavior on dy { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

                        Row {
                            id: errorRow
                            anchors.centerIn: parent
                            spacing: 7

                            Rectangle {
                                width: 14
                                height: 14
                                radius: 7
                                color: "#FF5C7C"
                                anchors.verticalCenter: parent.verticalCenter

                                Text {
                                    anchors.centerIn: parent
                                    text: "!"
                                    color: "#1A0508"
                                    font.family: root.uiFont
                                    font.pixelSize: 10
                                    font.weight: Font.Bold
                                }
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: root.lastError
                                color: "#FFFFFF"
                                font.family: root.uiFont
                                font.pixelSize: 12
                                font.weight: Font.Medium
                                font.letterSpacing: 0.2
                            }
                        }
                    }
                }
            }

            // Power controls
            Row {
                visible: win.isPrimary
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 36
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 12
                opacity: win.clusterP * (1 - win.launchP)

                Repeater {
                    model: [
                        { label: "Restart", cmd: ["systemctl", "reboot"] },
                        { label: "Shut Down", cmd: ["systemctl", "poweroff"] }
                    ]

                    delegate: Rectangle {
                        id: powerBtn
                        required property var modelData
                        width: btnLabel.implicitWidth + 28
                        height: 32
                        radius: 16
                        color: btnMouse.pressed ? "#40FFFFFF" : (btnMouse.containsMouse ? "#30FFFFFF" : "#1AFFFFFF")
                        border.width: 1
                        border.color: "#2EFFFFFF"
                        scale: btnMouse.pressed ? 0.95 : 1

                        Behavior on color { ColorAnimation { duration: 140 } }
                        Behavior on scale { SpringAnimation { spring: 5; damping: 0.55; epsilon: 0.001 } }

                        Text {
                            id: btnLabel
                            anchors.centerIn: parent
                            text: powerBtn.modelData.label
                            color: "#F1F5F9"
                            font.family: root.uiFont
                            font.pixelSize: 13
                            font.weight: Font.Medium
                            font.letterSpacing: 0.2
                        }

                        MouseArea {
                            id: btnMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                powerProc.command = powerBtn.modelData.cmd;
                                powerProc.running = true;
                            }
                        }
                    }
                }
            }
        }
    }
}
