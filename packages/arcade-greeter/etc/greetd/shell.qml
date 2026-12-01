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

    // ---------------------------------------------------------------------
    // Configuration
    // ---------------------------------------------------------------------
    property string selectedUser: "arcade"
    property string errorText: ""
    property string authPrompt: "Enter your password"
    property string pendingPassword: ""
    property bool authenticating: false
    property bool awaitingResponse: false
    property bool passwordSent: false
    property bool passwordRejected: false
    property bool launching: false
    property var passwordInput: null
    property var launchAnimation: null

    Process {
        id: powerProc
    }

    // ---------------------------------------------------------------------
    // Greetd authentication
    // ---------------------------------------------------------------------
    Connections {
        target: Greetd

        function onAuthMessage(message, error, responseRequired, echoResponse) {
            if (error && message && message.length > 0) {
                root.errorText = message
                root.passwordRejected = false
            }

            if (!responseRequired)
                return

            // The first response requested by PAM is the password entered in
            // the field. Further prompts (for example, another PAM challenge)
            // are sent back to the same field for the user to answer.
            if (root.authenticating && !root.passwordSent) {
                Greetd.respond(root.pendingPassword)
                root.pendingPassword = ""
                root.passwordSent = true
                if (root.passwordInput) root.passwordInput.clear()
            } else {
                root.awaitingResponse = true
                if (message && message.length > 0)
                    root.authPrompt = message
            }
        }

        function onReadyToLaunch() {
            root.errorText = ""
            root.passwordRejected = false
            root.authenticating = false
            root.awaitingResponse = false
            root.launching = true
            if (root.launchAnimation) root.launchAnimation.start()
        }

        function onAuthFailure(message) {
            root.authenticating = false
            root.awaitingResponse = false
            root.passwordSent = false
            root.pendingPassword = ""
            root.passwordRejected = true
            root.errorText = "Incorrect password. Please try again."
            root.authPrompt = "Enter your password"
            if (root.passwordInput) {
                root.passwordInput.clear()
                root.passwordInput.forceActiveFocus()
            }
            console.warn("Arcade greeter authentication failed:", message)
        }

        function onError(message) {
            root.authenticating = false
            root.awaitingResponse = false
            root.passwordSent = false
            root.pendingPassword = ""
            root.passwordRejected = false
            root.errorText = message && message.length > 0
                ? message
                : "Unable to authenticate. Please try again."
            root.authPrompt = "Enter your password"
            if (root.passwordInput) {
                root.passwordInput.clear()
                root.passwordInput.forceActiveFocus()
            }
            console.warn("Arcade greeter error:", message)
        }
    }

    function runPowerCommand(command) {
        powerProc.command = command
        powerProc.running = true
    }

    function submitLogin(password) {
        if ((root.authenticating && !root.awaitingResponse) || root.launching)
            return

        if (password.length === 0 && root.selectedUser.trim() !== "arcade") {
            root.errorText = "Please enter your password."
            root.passwordRejected = false
            if (root.passwordInput) root.passwordInput.forceActiveFocus()
            return
        }

        if (!Greetd.available) {
            root.errorText = "Authentication service is unavailable."
            root.passwordRejected = false
            return
        }

        root.errorText = ""
        root.passwordRejected = false

        // Handle an additional PAM prompt without creating a second session.
        if (root.awaitingResponse) {
            root.authenticating = true
            Greetd.respond(password)
            root.awaitingResponse = false
            root.passwordSent = true
            if (root.passwordInput) root.passwordInput.clear()
            return
        }

        if (root.selectedUser.trim().length === 0) {
            root.errorText = "Enter a username to continue."
            return
        }

        root.authPrompt = "Enter your password"
        root.pendingPassword = password
        root.passwordSent = false
        root.authenticating = true
        Greetd.createSession(root.selectedUser)
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win
            required property var modelData
            screen: modelData

            color: "#080D16"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            // -----------------------------------------------------------------
            // Wallpaper and contrast layers
            // -----------------------------------------------------------------
            Item {
                id: backdrop
                anchors.fill: parent
                opacity: 0

                NumberAnimation on opacity {
                    from: 0
                    to: 1
                    duration: 650
                    easing.type: Easing.OutCubic
                    running: true
                }

                Image {
                    id: wallpaper
                    anchors.fill: parent
                    source: "file:///usr/share/wallpapers/Arcade/contents/images/3840x2160.png"
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: true
                    visible: false
                }

                MultiEffect {
                    anchors.fill: parent
                    source: wallpaper
                    blurEnabled: true
                    blur: 0.12
                    blurMax: 24
                    autoPaddingEnabled: false
                }

                // Darken the image without hiding its detail. The horizontal
                // gradient leaves the landscape visible on the left and gives
                // the login panel a quieter, darker area on the right.
                Rectangle {
                    anchors.fill: parent
                    color: "#35060B14"
                }

                Rectangle {
                    anchors.fill: parent
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: "#30050A12" }
                        GradientStop { position: 0.48; color: "#65070D18" }
                        GradientStop { position: 1.0; color: "#B8070C16" }
                    }
                }

                Rectangle {
                    anchors.fill: parent
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: "#46050A12" }
                        GradientStop { position: 0.55; color: "#08050A12" }
                        GradientStop { position: 1.0; color: "#75050A12" }
                    }
                }
            }

            // -----------------------------------------------------------------
            // Brand mark
            // -----------------------------------------------------------------
            Row {
                id: brand
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.leftMargin: Math.max(34, win.width * 0.055)
                anchors.topMargin: 38
                spacing: 12

                Rectangle {
                    width: 38
                    height: 38
                    radius: 12
                    color: "#26FFFFFF"
                    border.width: 1
                    border.color: "#55FFFFFF"

                    Image {
                        id: brandLogo
                        anchors.centerIn: parent
                        width: 24
                        height: 24
                        source: "file:///usr/share/calamares/branding/arcade/arcade-logo.png"
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        visible: status === Image.Ready
                    }

                    Text {
                        anchors.centerIn: parent
                        text: "A"
                        color: "#FFFFFF"
                        font.family: "Noto Sans"
                        font.pixelSize: 21
                        font.weight: Font.DemiBold
                        visible: brandLogo.status !== Image.Ready
                    }
                }

                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2

                    Text {
                        text: "ARCADE"
                        color: "#F7FAFF"
                        font.family: "Noto Sans"
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                        font.letterSpacing: 2.2
                    }

                    Text {
                        text: "SECURE SESSION"
                        color: "#AAB7C8"
                        font.family: "Noto Sans"
                        font.pixelSize: 9
                        font.weight: Font.Medium
                        font.letterSpacing: 1.6
                    }
                }
            }

            // -----------------------------------------------------------------
            // Editorial clock panel — hidden on narrow displays
            // -----------------------------------------------------------------
            Column {
                id: clockPanel
                visible: win.width > 1080
                x: Math.max(48, win.width * 0.085)
                y: Math.max(170, win.height * 0.34)
                width: Math.min(590, win.width * 0.38)
                spacing: 10

                property date now: new Date()

                Timer {
                    interval: 1000
                    running: true
                    repeat: true
                    onTriggered: clockPanel.now = new Date()
                }

                Text {
                    text: Qt.formatDate(clockPanel.now, "dddd, MMMM d")
                    color: "#D7E1EE"
                    font.family: "Noto Sans"
                    font.pixelSize: 19
                    font.weight: Font.Medium
                }

                Text {
                    text: Qt.formatTime(clockPanel.now, "HH:mm")
                    color: "#FFFFFF"
                    font.family: "Noto Sans"
                    font.pixelSize: Math.min(112, Math.max(72, win.height * 0.115))
                    font.weight: Font.DemiBold
                    font.letterSpacing: -3
                }

                Rectangle {
                    width: 54
                    height: 3
                    radius: 2
                    color: "#DCE7F4"
                    opacity: 0.85
                }

                Text {
                    text: "Welcome back."
                    color: "#F0F4FA"
                    font.family: "Noto Sans"
                    font.pixelSize: 25
                    font.weight: Font.Medium
                }

                Text {
                    width: parent.width
                    text: "Your workspace is ready when you are."
                    color: "#B5C1D0"
                    font.family: "Noto Sans"
                    font.pixelSize: 15
                    wrapMode: Text.WordWrap
                }
            }

            // -----------------------------------------------------------------
            // Login panel
            // -----------------------------------------------------------------
            Rectangle {
                id: loginCard
                width: Math.min(438, win.width - 40)
                height: Math.max(500, loginColumn.implicitHeight + 56)
                x: win.width > 1080
                    ? win.width - width - Math.max(54, win.width * 0.09)
                    : (win.width - width) / 2
                y: Math.max(24, (win.height - height) / 2 + 18)
                radius: 26
                color: "#D9101724"
                border.width: 1
                border.color: "#42FFFFFF"
                clip: true

                // A soft highlight makes the glass panel feel layered without
                // turning it into a bright, distracting card.
                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    height: 1
                    color: "#70FFFFFF"
                }

                Column {
                    id: loginColumn
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.leftMargin: 36
                    anchors.rightMargin: 36
                    anchors.topMargin: 30
                    spacing: 13

                    Item { width: 1; height: 2 }

                    Rectangle {
                        width: 62
                        height: 62
                        radius: 31
                        color: "#26384C"
                        border.width: 1
                        border.color: "#55FFFFFF"
                        anchors.horizontalCenter: parent.horizontalCenter

                        Image {
                            id: avatarImage
                            anchors.centerIn: parent
                            width: 38
                            height: 38
                            source: "file:///usr/share/calamares/branding/arcade/arcade-logo.png"
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                            visible: status === Image.Ready
                        }

                        Text {
                            anchors.centerIn: parent
                            text: "A"
                            color: "#FFFFFF"
                            font.family: "Noto Sans"
                            font.pixelSize: 27
                            font.weight: Font.DemiBold
                            visible: avatarImage.status !== Image.Ready
                        }
                    }

                    Text {
                        width: parent.width
                        text: "Welcome back"
                        color: "#FFFFFF"
                        horizontalAlignment: Text.AlignHCenter
                        font.family: "Noto Sans"
                        font.pixelSize: 27
                        font.weight: Font.DemiBold
                    }

                    Text {
                        width: parent.width
                        text: "Sign in to your Arcade session"
                        color: "#AEBACC"
                        horizontalAlignment: Text.AlignHCenter
                        font.family: "Noto Sans"
                        font.pixelSize: 13
                    }

                    Item { width: 1; height: 3 }

                    Text {
                        text: "USERNAME"
                        color: "#AAB7C8"
                        font.family: "Noto Sans"
                        font.pixelSize: 10
                        font.weight: Font.DemiBold
                        font.letterSpacing: 1.4
                    }

                    TextField {
                        id: userField
                        width: parent.width
                        height: 48
                        text: root.selectedUser
                        color: "#F7FAFF"
                        selectionColor: "#587DAA"
                        selectedTextColor: "#FFFFFF"
                        leftPadding: 15
                        rightPadding: 15
                        font.family: "Noto Sans"
                        font.pixelSize: 14
                        onTextChanged: root.selectedUser = text
                        background: Rectangle {
                            radius: 12
                            color: userField.activeFocus ? "#27364A" : "#1C293A"
                            border.width: 1
                            border.color: userField.activeFocus ? "#829BB9" : "#36FFFFFF"
                        }
                    }

                    Text {
                        text: "PASSWORD"
                        color: "#AAB7C8"
                        font.family: "Noto Sans"
                        font.pixelSize: 10
                        font.weight: Font.DemiBold
                        font.letterSpacing: 1.4
                    }

                    Rectangle {
                        id: passwordFrame
                        width: parent.width
                        height: 54
                        radius: 12
                        color: root.passwordRejected ? "#30202A36" : "#1C293A"
                        border.width: root.errorText.length > 0 ? 1.5 : 1
                        border.color: root.errorText.length > 0
                            ? "#FFFF6878"
                            : passField.activeFocus ? "#8AA6C7" : "#36FFFFFF"

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 15
                            anchors.rightMargin: 7
                            spacing: 8

                            TextField {
                                id: passField
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                echoMode: TextInput.Password
                                placeholderText: root.passwordRejected
                                    ? "Incorrect password"
                                    : root.errorText.length > 0
                                        ? "Try again"
                                        : root.authPrompt
                                placeholderTextColor: root.passwordRejected
                                    ? "#FFFF9AA4"
                                    : "#8190A4"
                                color: "#FFFFFF"
                                selectionColor: "#587DAA"
                                selectedTextColor: "#FFFFFF"
                                font.family: "Noto Sans"
                                font.pixelSize: 14
                                leftPadding: 0
                                rightPadding: 0
                                focus: true
                                background: Item {}
                                enabled: !root.launching
                                onTextEdited: {
                                    if (root.errorText.length > 0) {
                                        root.errorText = ""
                                        root.passwordRejected = false
                                    }
                                }
                                Keys.onReturnPressed: root.submitLogin(passField.text)
                                Keys.onEnterPressed: root.submitLogin(passField.text)
                            }

                            Rectangle {
                                Layout.preferredWidth: 38
                                Layout.preferredHeight: 38
                                radius: 11
                                color: root.authenticating
                                    ? "#6B7F99"
                                    : submitMouse.containsMouse ? "#FFFFFF" : "#E7EDF5"
                                opacity: root.authenticating ? 0.85 : 1

                                Text {
                                    anchors.centerIn: parent
                                    text: root.authenticating ? "···" : "→"
                                    color: "#152235"
                                    font.family: "Noto Sans"
                                    font.pixelSize: root.authenticating ? 18 : 22
                                    font.weight: Font.DemiBold
                                }

                                MouseArea {
                                    id: submitMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    enabled: !root.authenticating && !root.launching
                                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onClicked: root.submitLogin(passField.text)
                                }
                            }
                        }
                    }

                    // The error is deliberately repeated inside the field
                    // (placeholder + red border) and directly below it.
                    Text {
                        width: parent.width
                        height: 18
                        visible: root.errorText.length > 0
                        text: root.errorText.length > 0 ? "!  " + root.errorText : ""
                        color: root.passwordRejected ? "#FFFF8792" : "#FFFFB07A"
                        font.family: "Noto Sans"
                        font.pixelSize: 11
                        elide: Text.ElideRight
                    }

                    Text {
                        width: parent.width
                        text: root.launching
                            ? "Starting your session…"
                            : root.authenticating
                                ? "Verifying your credentials…"
                                : "Press Enter to sign in"
                        color: "#8291A5"
                        horizontalAlignment: Text.AlignHCenter
                        font.family: "Noto Sans"
                        font.pixelSize: 11
                    }
                }
            }

            // -----------------------------------------------------------------
            // Power actions
            // -----------------------------------------------------------------
            Row {
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.rightMargin: 34
                anchors.bottomMargin: 28
                spacing: 10

                Repeater {
                    model: [
                        { label: "Restart", symbol: "↻", command: ["systemctl", "reboot"] },
                        { label: "Shut down", symbol: "⏻", command: ["systemctl", "poweroff"] }
                    ]

                    delegate: Rectangle {
                        required property var modelData
                        width: powerLabel.implicitWidth + 56
                        height: 40
                        radius: 20
                        color: powerMouse.containsMouse ? "#36FFFFFF" : "#1CFFFFFF"
                        border.width: 1
                        border.color: "#36FFFFFF"
                        opacity: powerProc.running ? 0.55 : 1

                        Row {
                            anchors.centerIn: parent
                            spacing: 8

                            Text {
                                text: modelData.symbol
                                color: "#E8EEF7"
                                font.family: "Noto Sans"
                                font.pixelSize: 16
                            }

                            Text {
                                id: powerLabel
                                text: modelData.label
                                color: "#E8EEF7"
                                font.family: "Noto Sans"
                                font.pixelSize: 11
                                font.weight: Font.Medium
                            }
                        }

                        MouseArea {
                            id: powerMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: !powerProc.running
                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: {
                                root.runPowerCommand(modelData.command)
                            }
                        }
                    }
                }
            }

            // Give the password box keyboard focus as soon as the greeter is
            // ready, while still allowing the username field to be edited.
            Component.onCompleted: {
                root.passwordInput = passField
                root.launchAnimation = launchFade
                passField.forceActiveFocus()
            }

            SequentialAnimation {
                id: launchFade

                NumberAnimation {
                    target: win
                    property: "opacity"
                    to: 0
                    duration: 260
                    easing.type: Easing.OutCubic
                }

                ScriptAction {
                    script: Greetd.launch(["arcade-session"])
                }
            }
        }
    }
}
