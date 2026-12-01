pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Greetd
import Quickshell.Services.UPower

ShellRoot {
    id: root

    readonly property string passwordlessUser: "arcade"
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
    property bool busy: false
    property bool launching: false
    property string pendingPassword: ""
    readonly property bool passwordless: selectedUser.trim() === passwordlessUser
    readonly property bool hasBattery: UPower.displayDevice.ready && UPower.displayDevice.isPresent
    readonly property int batteryPercent: hasBattery ? Math.round(UPower.displayDevice.percentage) : -1
    readonly property string powerStatus: hasBattery ? (UPower.onBattery ? "On battery" : "Charging / AC") : "AC power"

    signal loginFailed()

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    Process {
        id: powerProc
    }

    Timer {
        id: launchTimer
        interval: 460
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
            root.errorText = "";
            root.launching = true;
            launchTimer.restart();
        }

        function onAuthFailure(message) {
            root.resetAttempt("Incorrect password");
        }

        function onError(error) {
            root.resetAttempt("Login failed. Please try again.");
        }
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win
            required property var modelData
            readonly property bool isPrimary: modelData === Quickshell.screens[0]

            // The greeter contracts into a lock badge while greetd hands off to the desktop.
            property real morphP: 0
            property real badgeFade: 0
            readonly property real targetMorph: root.launching ? 0 : 1

            SequentialAnimation {
                id: openSeq
                running: true
                NumberAnimation { target: win; property: "badgeFade"; from: 0; to: 1; duration: 220; easing.type: Easing.OutCubic }
                NumberAnimation { target: win; property: "morphP"; from: 0; to: 1; duration: 420; easing.type: Easing.OutCubic }
            }

            Connections {
                target: root
                function onLaunchingChanged() {
                    if (root.launching) {
                        closeSeq.start();
                    }
                }
                function onLoginFailed() {
                    shakeAnim.restart();
                    passField.text = "";
                    if (win.isPrimary)
                        passField.forceActiveFocus();
                }
            }

            SequentialAnimation {
                id: closeSeq
                NumberAnimation { target: win; property: "morphP"; to: 0; duration: 300; easing.type: Easing.InOutCubic }
                NumberAnimation { target: win; property: "badgeFade"; to: 0; duration: 150; easing.type: Easing.InCubic }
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

            // Fullscreen wallpaper that smoothly blurs on lock and unblurs on unlock (zero black screen)
            Item {
                anchors.fill: parent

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
                    blur: 0.55 * win.morphP
                    brightness: -0.04 * win.morphP
                }
            }

            // Centered Caelestia-style frosted glass morphing card
            Item {
                id: cardWrapper
                visible: win.isPrimary
                anchors.centerIn: parent

                readonly property real fullW: Math.min(960, win.width - 64)
                readonly property real fullH: Math.min(540, win.height - 64)

                width: 132 + (fullW - 132) * win.morphP
                height: 132 + (fullH - 132) * win.morphP
                opacity: win.badgeFade
                scale: 0.72 + 0.28 * win.badgeFade
                rotation: (1 - win.badgeFade) * -25

                property real shakeT: 1
                readonly property real shakeX: 18 * Math.exp(-4 * shakeT) * Math.sin(shakeT * 7 * Math.PI)
                transform: Translate { x: cardWrapper.shakeX }

                NumberAnimation {
                    id: shakeAnim
                    target: cardWrapper
                    property: "shakeT"
                    from: 0
                    to: 1
                    duration: 550
                }

                layer.enabled: true
                layer.effect: MultiEffect {
                    shadowEnabled: true
                    shadowColor: "#000000"
                    shadowOpacity: 0.35
                    shadowBlur: 0.9
                    shadowVerticalOffset: 10
                }

                // Material 3 Frosted Glass Surface
                Rectangle {
                    id: glassSurface
                    anchors.fill: parent
                    radius: 34 - 4 * win.morphP
                    color: "#DDF5F3F7"
                    border.width: 1.5
                    border.color: "#EEFFFFFF"
                }

                // Lock Badge Icon (visible when morphed down to 132x132)
                Item {
                    anchors.centerIn: parent
                    width: 64
                    height: 64
                    opacity: Math.max(0, 1 - win.morphP * 2.5)
                    visible: opacity > 0.01

                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 6
                        width: 28
                        height: 26
                        radius: 14
                        color: "transparent"
                        border.width: 6
                        border.color: "#2C333F"
                    }

                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 22
                        width: 44
                        height: 34
                        radius: 10
                        color: "#2C333F"

                        Canvas {
                            anchors.centerIn: parent
                            width: 16
                            height: 16
                            onPaint: {
                                var ctx = getContext("2d");
                                ctx.clearRect(0, 0, width, height);
                                ctx.fillStyle = "#EBF0F7";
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

                // Expanded 3-Column Caelestia Layout (no clock animation!)
                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 26
                    spacing: 18
                    opacity: Math.max(0, (win.morphP - 0.55) / 0.45)
                    visible: opacity > 0.01

                    // LEFT COLUMN: System & Session Info Cards
                    ColumnLayout {
                        Layout.preferredWidth: 230
                        Layout.fillHeight: true
                        spacing: 12

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 142
                            radius: 24
                            color: "#BFFFFFFF"
                            border.width: 1
                            border.color: "#CFFFFFFF"

                            Column {
                                anchors.fill: parent
                                anchors.leftMargin: 24
                                anchors.topMargin: 20
                                spacing: 7
                                Text { text: "Power"; color: "#596170"; font.family: root.uiFont; font.pixelSize: 15 }
                                Row {
                                    spacing: 10
                                    Text { text: root.batteryPercent >= 0 ? root.batteryPercent + "%" : "—"; color: "#394B70"; font.family: root.uiFont; font.pixelSize: 38; font.weight: Font.Bold }
                                    Text { text: "▰"; color: "#596170"; font.pixelSize: 30; anchors.verticalCenter: parent.verticalCenter }
                                }
                                Text { text: root.powerStatus; color: "#8A8E98"; font.family: root.uiFont; font.pixelSize: 11 }
                            }
                        }

                        // Brand & OS Card
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 20
                            color: "#80FFFFFF"
                            border.width: 1
                            border.color: "#B0FFFFFF"

                            Column {
                                anchors.fill: parent
                                anchors.margins: 16
                                spacing: 8

                                Row {
                                    spacing: 10
                                    Rectangle {
                                        width: 24
                                        height: 24
                                        radius: 8
                                        color: "#4A638F"
                                        Text {
                                            anchors.centerIn: parent
                                            text: "A"
                                            color: "#FFFFFF"
                                            font.family: root.uiFont
                                            font.pixelSize: 14
                                            font.weight: Font.Bold
                                        }
                                    }
                                    Text {
                                        text: "Arcade OS"
                                        color: "#1B2432"
                                        font.family: root.uiFont
                                        font.pixelSize: 15
                                        font.weight: Font.Bold
                                    }
                                }

                                Rectangle {
                                    width: parent.width
                                    height: 1
                                    color: "#201B2432"
                                }

                                Text {
                                    text: "DE   : Arcade Crystal"
                                    color: "#334155"
                                    font.family: root.uiFont
                                    font.pixelSize: 12
                                    font.weight: Font.Medium
                                }
                                Text {
                                    text: "WM   : Hyprland"
                                    color: "#334155"
                                    font.family: root.uiFont
                                    font.pixelSize: 12
                                    font.weight: Font.Medium
                                }
                                Text {
                                    text: "USER : " + root.selectedUser
                                    color: "#334155"
                                    font.family: root.uiFont
                                    font.pixelSize: 12
                                    font.weight: Font.Medium
                                }
                                Text {
                                    text: "POWER: " + root.powerStatus
                                    color: "#334155"
                                    font.family: root.uiFont
                                    font.pixelSize: 12
                                    font.weight: Font.Medium
                                }
                            }
                        }

                        // Media status, without invented track metadata.
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 112
                            radius: 20
                            color: "#80FFFFFF"
                            border.width: 1
                            border.color: "#B0FFFFFF"

                            Column {
                                anchors.centerIn: parent
                                spacing: 4
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: "Welcome back"
                                    color: "#1B2432"
                                    font.family: root.uiFont
                                    font.pixelSize: 15
                                    font.weight: Font.DemiBold
                                }
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: root.passwordless ? "Guest session ready" : "Sign in to continue"
                                    color: "#64748B"
                                    font.family: root.uiFont
                                    font.pixelSize: 12
                                }
                            }
                        }
                    }

                    // CENTER COLUMN: large clock, account, and login controls
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: 14

                        Item { Layout.fillHeight: true }

                        // Clock & Date (static, no animation)
                        Column {
                            Layout.alignment: Qt.AlignHCenter
                            spacing: 2

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: Qt.formatTime(clock.date, "hh:mm AP")
                                color: "#1E293B"
                                font.family: root.uiFont
                                font.pixelSize: 62
                                font.weight: Font.Bold
                                font.letterSpacing: -1
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: Qt.formatDate(clock.date, "dddd • dd MMM").toUpperCase()
                                color: "#475569"
                                font.family: root.uiFont
                                font.pixelSize: 12
                                font.weight: Font.DemiBold
                                font.letterSpacing: 1.5
                            }
                        }

                        // Circular Avatar
                        Rectangle {
                            Layout.alignment: Qt.AlignHCenter
                            width: 116
                            height: 116
                            radius: 58
                            color: "#CCFFFFFF"
                            border.width: 2
                            border.color: "#4A7BD0"

                            Text {
                                anchors.centerIn: parent
                                text: root.selectedUser.trim().length ? root.selectedUser.trim().charAt(0).toUpperCase() : "?"
                                color: "#465574"
                                font.family: root.uiFont
                                font.pixelSize: 48
                                font.weight: Font.Medium
                            }
                        }

                        // Editable Username
                        TextField {
                            id: userField
                            Layout.alignment: Qt.AlignHCenter
                            Layout.preferredWidth: 180
                            Layout.preferredHeight: 30
                            text: root.selectedUser
                            readOnly: root.busy
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            color: "#1E293B"
                            font.family: root.uiFont
                            font.pixelSize: 16
                            font.weight: Font.DemiBold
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
                                radius: 15
                                color: userField.activeFocus ? "#60FFFFFF" : "transparent"
                            }
                        }

                        // Material 3 Frosted Password Pill with Geometric Shapes
                        Rectangle {
                            id: passPill
                            Layout.alignment: Qt.AlignHCenter
                            Layout.preferredWidth: 270
                            Layout.preferredHeight: 42
                            radius: 21
                            readonly property bool hasError: root.errorText.length > 0
                            color: hasError ? "#35EF4444" : "#B8FFFFFF"
                            border.width: 1.5
                            border.color: hasError ? "#EF4444" : (passField.activeFocus ? "#4A7BD0" : "#D0FFFFFF")

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 16
                                anchors.rightMargin: 6
                                spacing: 6

                                TextField {
                                    id: passField
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    echoMode: TextInput.Password
                                    readOnly: root.busy
                                    focus: win.isPrimary
                                    placeholderText: root.passwordless ? "Press Enter to unlock" : "Enter your password"
                                    placeholderTextColor: "#64748B"
                                    color: "transparent"
                                    cursorVisible: text.length === 0
                                    selectionColor: "#4A7BD0"
                                    selectedTextColor: "transparent"
                                    font.family: root.uiFont
                                    font.pixelSize: 14
                                    background: Item {}
                                    onTextEdited: root.errorText = ""
                                    onAccepted: root.submitLogin(passField.text)

                                    Row {
                                        anchors.verticalCenter: parent.verticalCenter
                                        anchors.left: parent.left
                                        spacing: 6
                                        visible: passField.text.length > 0

                                        Repeater {
                                            model: Math.min(passField.text.length, 16)
                                            delegate: Item {
                                                required property int index
                                                width: 10
                                                height: 10
                                                scale: 0
                                                NumberAnimation on scale {
                                                    from: 0; to: 1; duration: 160
                                                    easing.type: Easing.OutBack; easing.overshoot: 1.4
                                                    running: true
                                                }
                                                Rectangle {
                                                    anchors.centerIn: parent
                                                    width: (index % 4 === 2) ? 8 : 9
                                                    height: (index % 4 === 2) ? 8 : 9
                                                    radius: (index % 4 === 0) ? 5 : (index % 4 === 1 ? 2 : 1)
                                                    rotation: (index % 4 === 2) ? 45 : 0
                                                    color: "#1E293B"
                                                }
                                            }
                                        }
                                    }
                                }

                                Rectangle {
                                    Layout.preferredWidth: 30
                                    Layout.preferredHeight: 30
                                    radius: 15
                                    color: submitMouse.containsMouse ? "#3B68B8" : "#4A7BD0"

                                    Text {
                                        anchors.centerIn: parent
                                        text: root.busy ? "…" : "→"
                                        color: "#FFFFFF"
                                        font.pixelSize: 15
                                        font.bold: true
                                    }

                                    MouseArea {
                                        id: submitMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        enabled: !root.busy && !root.launching
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.submitLogin(passField.text)
                                    }
                                }
                            }
                        }

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: root.errorText.length > 0 ? root.errorText : (root.busy ? "Signing in…" : "Enter to sign in")
                            color: root.errorText.length > 0 ? "#DC2626" : "#64748B"
                            font.family: root.uiFont
                            font.pixelSize: 11
                            font.weight: Font.Medium
                        }

                        Item { Layout.fillHeight: true }
                    }

                    // RIGHT COLUMN: Power & Session Controls
                    ColumnLayout {
                        Layout.preferredWidth: 230
                        Layout.fillHeight: true
                        spacing: 12

                        Item { Layout.preferredHeight: 66 }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 20
                            color: "#80FFFFFF"
                            border.width: 1
                            border.color: "#B0FFFFFF"

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 16
                                spacing: 10

                                Text {
                                    text: "Session"
                                    color: "#1B2432"
                                    font.family: root.uiFont
                                    font.pixelSize: 14
                                    font.weight: Font.Bold
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    height: 1
                                    color: "#201B2432"
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 58
                                    radius: 14
                                    color: "#A7E9EAF2"
                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.margins: 10
                                        spacing: 8
                                        Text { text: "◉"; color: "#52627E"; font.pixelSize: 20 }
                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 2
                                            Text { text: root.selectedUser; color: "#404858"; font.family: root.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold }
                                            Text { text: root.passwordless ? "Guest session" : "Password required"; color: "#697180"; font.family: root.uiFont; font.pixelSize: 11; elide: Text.ElideRight }
                                        }
                                    }
                                }
                                Item { Layout.fillHeight: true }
                                Repeater {
                                    model: [ { label: "Restart", cmd: ["systemctl", "reboot"] }, { label: "Shut Down", cmd: ["systemctl", "poweroff"] } ]
                                    delegate: Text {
                                        required property var modelData
                                        Layout.alignment: Qt.AlignHCenter
                                        text: modelData.label
                                        color: "#727987"
                                        font.family: root.uiFont
                                        font.pixelSize: 11
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { powerProc.command = modelData.cmd; powerProc.running = true } }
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
