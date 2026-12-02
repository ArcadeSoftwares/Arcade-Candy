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
    readonly property string fallbackWallpaper: "file:///usr/share/wallpapers/Arcade/contents/images/3840x2160.png"
    readonly property var unsplashWallpapers: [
        "https://images.unsplash.com/photo-1506744038136-46273834b3fb?auto=format&fit=crop&w=2560&q=85",
        "https://images.unsplash.com/photo-1470071459604-3b5ec3a7fe05?auto=format&fit=crop&w=2560&q=85",
        "https://images.unsplash.com/photo-1441974231531-c6227db76b6e?auto=format&fit=crop&w=2560&q=85",
        "https://images.unsplash.com/photo-1511497584788-876760111969?auto=format&fit=crop&w=2560&q=85",
        "https://images.unsplash.com/photo-1464822759023-fed622ff2c3b?auto=format&fit=crop&w=2560&q=85",
        "https://images.unsplash.com/photo-1501785888041-af3ef285b470?auto=format&fit=crop&w=2560&q=85",
        "https://images.unsplash.com/photo-1472214103451-9374bd1c798e?auto=format&fit=crop&w=2560&q=85",
        "https://images.unsplash.com/photo-1433086966358-54859d0ed716?auto=format&fit=crop&w=2560&q=85"
    ]
    property string activeWallpaper: unsplashWallpapers[Math.floor(Math.random() * unsplashWallpapers.length)]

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
    property bool unlockOpen: false
    property bool showPassword: false
    property bool userMenuOpen: false
    property bool powerMenuOpen: false

    readonly property bool passwordless: selectedUser.trim() === passwordlessUser
    readonly property bool hasBattery: UPower.displayDevice.ready && UPower.displayDevice.isPresent
    readonly property int batteryPercent: hasBattery ? Math.round(UPower.displayDevice.percentage) : 100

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
        interval: 360
        onTriggered: Greetd.launch(["arcade-session"])
    }

    function showError(text) {
        root.errorText = text;
        root.unlockOpen = true;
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

    // Rounded thin-blur frosted glass surface using MultiEffect maskSource (no rectangular corner bleed)
    component ThinBlurGlass: Item {
        id: glassRoot
        required property Item sourceLayer
        required property Item rootContainer
        property real glassRadius: 24
        property color tintColor: Qt.rgba(0.20, 0.23, 0.28, 0.34)
        property color borderColor: Qt.rgba(1, 1, 1, 0.30)
        property real blurAmount: 0.58

        readonly property point mappedPos: glassRoot.mapToItem(rootContainer, 0, 0)

        ShaderEffectSource {
            id: bgSlice
            anchors.fill: parent
            sourceItem: glassRoot.sourceLayer
            sourceRect: Qt.rect(glassRoot.mappedPos.x, glassRoot.mappedPos.y, glassRoot.width, glassRoot.height)
            live: true
            visible: false
        }

        Rectangle {
            id: pillMask
            anchors.fill: parent
            radius: glassRoot.glassRadius
            color: "#FFFFFF"
            visible: false
            layer.enabled: true
        }

        MultiEffect {
            anchors.fill: parent
            source: bgSlice
            autoPaddingEnabled: false
            blurEnabled: true
            blurMax: 40
            blur: glassRoot.blurAmount
            saturation: 0.14
            maskEnabled: true
            maskSource: pillMask
        }

        Rectangle {
            anchors.fill: parent
            radius: glassRoot.glassRadius
            color: glassRoot.tintColor
            border.width: 1
            border.color: glassRoot.borderColor
            antialiasing: true
        }
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win
            required property var modelData
            readonly property bool isPrimary: modelData === Quickshell.screens[0]

            property real enterProgress: 0
            property real swipeStartY: 0

            NumberAnimation {
                id: enterAnim
                target: win
                property: "enterProgress"
                from: 0
                to: 1
                duration: 420
                easing.type: Easing.OutCubic
                running: true
            }

            NumberAnimation {
                id: exitAnim
                target: win
                property: "enterProgress"
                to: 0
                duration: 280
                easing.type: Easing.InCubic
                running: root.launching
            }

            Connections {
                target: root
                function onLoginFailed() {
                    shakeAnim.restart();
                    passField.text = "";
                    if (win.isPrimary)
                        passField.forceActiveFocus();
                }
                function onUnlockOpenChanged() {
                    if (root.unlockOpen && win.isPrimary)
                        passField.forceActiveFocus();
                    else if (!root.unlockOpen && win.isPrimary)
                        keyCatcher.forceActiveFocus();
                }
            }

            screen: modelData
            color: "#0E1318"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: win.isPrimary ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            // Fullscreen wallpaper layer with smooth blur when password prompt is open
            Item {
                id: bgLayer
                anchors.fill: parent

                Item {
                    id: bgImages
                    anchors.fill: parent

                    Image {
                        id: fallbackBg
                        anchors.fill: parent
                        source: root.fallbackWallpaper
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                    }

                    Image {
                        id: unsplashBg
                        anchors.fill: parent
                        source: root.activeWallpaper
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        opacity: status === Image.Ready ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: 450; easing.type: Easing.OutCubic } }
                        onStatusChanged: {
                            if (status === Image.Error)
                                source = "";
                        }
                    }
                }

                MultiEffect {
                    anchors.fill: parent
                    source: bgImages
                    autoPaddingEnabled: false
                    blurEnabled: true
                    blurMax: 48
                    blur: root.unlockOpen ? 0.56 : 0.0
                    brightness: root.unlockOpen ? -0.06 : 0.0
                    Behavior on blur { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
                    Behavior on brightness { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
                }

                // Subtle top & bottom vignette for text legibility
                Rectangle {
                    anchors.fill: parent
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: "#42000000" }
                        GradientStop { position: 0.35; color: "#14000000" }
                        GradientStop { position: 0.72; color: "#1C000000" }
                        GradientStop { position: 1.0; color: "#52000000" }
                    }
                }
            }

            // Capture key presses / click / swipe up anywhere on primary screen to open password prompt
            Item {
                id: keyCatcher
                anchors.fill: parent
                focus: win.isPrimary && !root.unlockOpen && !root.userMenuOpen

                Keys.onPressed: event => {
                    if (!win.isPrimary || root.busy || root.launching) return;
                    if (event.key === Qt.Key_Escape) {
                        root.userMenuOpen = false;
                        root.powerMenuOpen = false;
                        return;
                    }
                    root.unlockOpen = true;
                    if (event.text && event.text.length > 0 && event.key !== Qt.Key_Return && event.key !== Qt.Key_Enter) {
                        passField.text += event.text;
                    }
                    passField.forceActiveFocus();
                    event.accepted = true;
                }

                MouseArea {
                    anchors.fill: parent
                    onPressed: mouse => {
                        win.swipeStartY = mouse.y;
                        root.powerMenuOpen = false;
                        root.userMenuOpen = false;
                    }
                    onReleased: mouse => {
                        if (!win.isPrimary) return;
                        if (win.swipeStartY - mouse.y > 40)
                            root.unlockOpen = true;
                    }
                    onClicked: {
                        if (win.isPrimary && !root.unlockOpen)
                            root.unlockOpen = true;
                    }
                }
            }

            // Top-right status icons (Bluetooth, Wi-Fi, Volume, Battery)
            Row {
                visible: win.isPrimary
                anchors.top: parent.top
                anchors.right: parent.right
                anchors.topMargin: 18
                anchors.rightMargin: 24
                spacing: 14
                opacity: win.enterProgress

                Canvas {
                    width: 14; height: 16
                    anchors.verticalCenter: parent.verticalCenter
                    onPaint: {
                        var ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);
                        ctx.strokeStyle = "#E6FFFFFF";
                        ctx.lineWidth = 1.4;
                        ctx.lineCap = "round";
                        ctx.lineJoin = "round";
                        ctx.beginPath();
                        ctx.moveTo(7, 2); ctx.lineTo(7, 14);
                        ctx.moveTo(7, 2); ctx.lineTo(11, 5); ctx.lineTo(3, 11);
                        ctx.moveTo(3, 5); ctx.lineTo(11, 11); ctx.lineTo(7, 14);
                        ctx.stroke();
                    }
                }

                Canvas {
                    width: 18; height: 16
                    anchors.verticalCenter: parent.verticalCenter
                    onPaint: {
                        var ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);
                        ctx.strokeStyle = "#E6FFFFFF";
                        ctx.fillStyle = "#E6FFFFFF";
                        ctx.lineWidth = 1.5;
                        ctx.lineCap = "round";
                        ctx.beginPath();
                        ctx.arc(9, 13, 1.3, 0, Math.PI * 2);
                        ctx.fill();
                        ctx.beginPath();
                        ctx.arc(9, 13, 4.5, Math.PI * 1.25, Math.PI * 1.75);
                        ctx.stroke();
                        ctx.beginPath();
                        ctx.arc(9, 13, 8.0, Math.PI * 1.22, Math.PI * 1.78);
                        ctx.stroke();
                    }
                }

                Canvas {
                    width: 18; height: 16
                    anchors.verticalCenter: parent.verticalCenter
                    onPaint: {
                        var ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);
                        ctx.fillStyle = "#E6FFFFFF";
                        ctx.strokeStyle = "#E6FFFFFF";
                        ctx.lineWidth = 1.4;
                        ctx.lineCap = "round";
                        ctx.beginPath();
                        ctx.moveTo(2, 6); ctx.lineTo(5, 6); ctx.lineTo(9, 3);
                        ctx.lineTo(9, 13); ctx.lineTo(5, 10); ctx.lineTo(2, 10);
                        ctx.closePath();
                        ctx.fill();
                        ctx.beginPath();
                        ctx.arc(9.5, 8, 3.2, -0.7, 0.7);
                        ctx.stroke();
                        ctx.beginPath();
                        ctx.arc(9.5, 8, 5.6, -0.7, 0.7);
                        ctx.stroke();
                    }
                }

                Item {
                    width: 26; height: 14
                    anchors.verticalCenter: parent.verticalCenter
                    Rectangle {
                        x: 0; y: 1; width: 22; height: 12; radius: 3
                        color: "transparent"
                        border.width: 1.3
                        border.color: "#E6FFFFFF"
                        Rectangle {
                            x: 2; y: 2; height: 8; radius: 1.5
                            width: Math.max(2, 18 * Math.min(100, root.batteryPercent) / 100)
                            color: "#E6FFFFFF"
                        }
                    }
                    Rectangle {
                        x: 23; y: 4; width: 2; height: 6; radius: 1
                        color: "#CCFFFFFF"
                    }
                }
            }

            // Top-center large thin clock & date
            Column {
                id: clockBlock
                anchors.top: parent.top
                anchors.topMargin: Math.max(54, win.height * 0.085)
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 4
                opacity: win.enterProgress
                transform: Translate { y: (1 - win.enterProgress) * -14 }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Qt.formatTime(clock.date, "hh:mm")
                    color: "#FFFFFF"
                    font.family: root.uiFont
                    font.pixelSize: Math.min(114, Math.max(72, win.height * 0.125))
                    font.weight: Font.Light
                    font.letterSpacing: -2
                    style: Text.Raised
                    styleColor: "#40000000"
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Qt.formatDate(clock.date, "dddd, MMMM d")
                    color: "#F2FFFFFF"
                    font.family: root.uiFont
                    font.pixelSize: Math.min(24, Math.max(17, win.height * 0.025))
                    font.weight: Font.Normal
                    style: Text.Raised
                    styleColor: "#40000000"
                }
            }

            // CENTER PASSWORD ENTRY VIEW (shown when user clicks / presses any key / swipes up)
            Column {
                id: centerPasswordArea
                visible: win.isPrimary && opacity > 0.01
                opacity: root.unlockOpen ? win.enterProgress : 0
                anchors.centerIn: parent
                anchors.verticalCenterOffset: 24
                spacing: 16

                Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

                property real shakeT: 1
                readonly property real shakeX: 16 * Math.exp(-4 * shakeT) * Math.sin(shakeT * 7 * Math.PI)
                transform: Translate {
                    x: centerPasswordArea.shakeX
                    y: root.unlockOpen ? 0 : 18
                    Behavior on y { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                }

                NumberAnimation {
                    id: shakeAnim
                    target: centerPasswordArea
                    property: "shakeT"
                    from: 0
                    to: 1
                    duration: 500
                }

                // User Avatar + Username + Chevron row
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 12

                    Rectangle {
                        width: 54
                        height: 54
                        radius: 27
                        anchors.verticalCenter: parent.verticalCenter
                        color: "#99FFFFFF"

                        Canvas {
                            anchors.fill: parent
                            onPaint: {
                                var ctx = getContext("2d");
                                ctx.clearRect(0, 0, width, height);
                                ctx.fillStyle = "#4B5563";
                                ctx.beginPath();
                                ctx.arc(27, 21, 8.5, 0, Math.PI * 2);
                                ctx.fill();
                                ctx.beginPath();
                                ctx.arc(27, 46, 16, Math.PI * 1.15, Math.PI * 1.85);
                                ctx.fill();
                            }
                        }
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.selectedUser.trim().length ? root.selectedUser.trim() : "Select user"
                        color: "#FFFFFF"
                        font.family: root.uiFont
                        font.pixelSize: 19
                        font.weight: Font.Medium
                        style: Text.Raised
                        styleColor: "#40000000"
                    }

                    Item {
                        width: 22
                        height: 22
                        anchors.verticalCenter: parent.verticalCenter
                        Canvas {
                            anchors.centerIn: parent
                            width: 12; height: 12
                            onPaint: {
                                var ctx = getContext("2d");
                                ctx.clearRect(0, 0, width, height);
                                ctx.strokeStyle = "#E6FFFFFF";
                                ctx.lineWidth = 1.8;
                                ctx.lineCap = "round";
                                ctx.lineJoin = "round";
                                ctx.beginPath();
                                ctx.moveTo(2, 4); ctx.lineTo(6, 8); ctx.lineTo(10, 4);
                                ctx.stroke();
                            }
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.userMenuOpen = !root.userMenuOpen;
                                if (root.userMenuOpen)
                                    customUserField.forceActiveFocus();
                            }
                        }
                    }
                }

                // User switcher popover (inline when chevron clicked)
                Item {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 256
                    height: root.userMenuOpen ? 100 : 0
                    clip: true
                    visible: height > 1
                    Behavior on height { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                    ThinBlurGlass {
                        anchors.fill: parent
                        sourceLayer: bgLayer
                        rootContainer: win.contentItem
                        glassRadius: 20
                        tintColor: Qt.rgba(0.14, 0.17, 0.22, 0.56)
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 8

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 32
                            radius: 11
                            color: root.selectedUser === "arcade" ? "#38FFFFFF" : "#18FFFFFF"
                            Text {
                                anchors.centerIn: parent
                                text: "arcade (Guest)"
                                color: "#FFFFFF"
                                font.family: root.uiFont
                                font.pixelSize: 12
                                font.weight: Font.Medium
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.selectedUser = "arcade";
                                    root.errorText = "";
                                    root.userMenuOpen = false;
                                    passField.forceActiveFocus();
                                }
                            }
                        }

                        TextField {
                            id: customUserField
                            Layout.fillWidth: true
                            Layout.preferredHeight: 34
                            text: root.selectedUser
                            placeholderText: "Username"
                            placeholderTextColor: "#99FFFFFF"
                            color: "#FFFFFF"
                            font.family: root.uiFont
                            font.pixelSize: 13
                            horizontalAlignment: Text.AlignHCenter
                            background: Rectangle {
                                radius: 11
                                color: "#22FFFFFF"
                                border.width: 1
                                border.color: customUserField.activeFocus ? "#88FFFFFF" : "#30FFFFFF"
                            }
                            onTextEdited: {
                                root.selectedUser = text;
                                root.errorText = "";
                            }
                            onAccepted: {
                                root.userMenuOpen = false;
                                passField.forceActiveFocus();
                            }
                        }
                    }
                }

                // "Enter password" label
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.passwordless ? "Press Enter to sign in" : "Enter password"
                    color: "#FFFFFF"
                    font.family: root.uiFont
                    font.pixelSize: 20
                    font.weight: Font.Normal
                    style: Text.Raised
                    styleColor: "#40000000"
                }

                // Password pill + circular '>' submit button side-by-side (matching screenshot 2)
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 12

                    Rectangle {
                        width: 280
                        height: 46
                        radius: 23
                        color: root.errorText.length > 0 ? Qt.rgba(0.85, 0.22, 0.26, 0.28) : Qt.rgba(1, 1, 1, 0.14)
                        border.width: 1.6
                        border.color: root.errorText.length > 0 ? "#EEFF6B6B" : "#E6FFFFFF"
                        antialiasing: true

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 18
                            anchors.rightMargin: 12
                            spacing: 8

                            TextField {
                                id: passField
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                echoMode: root.showPassword ? TextInput.Normal : TextInput.Password
                                readOnly: root.busy
                                placeholderText: root.passwordless ? "Guest (optional)" : ""
                                placeholderTextColor: "#99FFFFFF"
                                color: root.showPassword ? "#FFFFFF" : "transparent"
                                cursorVisible: root.showPassword || text.length === 0
                                selectionColor: "#66FFFFFF"
                                selectedTextColor: "transparent"
                                font.family: root.uiFont
                                font.pixelSize: 15
                                background: Item {}
                                onTextEdited: root.errorText = ""
                                onAccepted: root.submitLogin(passField.text)
                                Keys.onEscapePressed: {
                                    text = "";
                                    root.errorText = "";
                                    root.userMenuOpen = false;
                                    root.unlockOpen = false;
                                }

                                Row {
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.left: parent.left
                                    spacing: 7
                                    visible: !root.showPassword && passField.text.length > 0

                                    Repeater {
                                        model: Math.min(passField.text.length, 16)
                                        delegate: Item {
                                            required property int index
                                            width: 8
                                            height: 8
                                            scale: 0
                                            NumberAnimation on scale {
                                                from: 0; to: 1; duration: 140
                                                easing.type: Easing.OutBack; easing.overshoot: 1.3
                                                running: true
                                            }
                                            Rectangle {
                                                anchors.centerIn: parent
                                                width: 7
                                                height: 7
                                                radius: 3.5
                                                color: "#F5FFFFFF"
                                            }
                                        }
                                    }
                                }
                            }

                            // Eye toggle icon inside right of password pill
                            Item {
                                Layout.preferredWidth: 26
                                Layout.preferredHeight: 26

                                Canvas {
                                    anchors.centerIn: parent
                                    width: 18; height: 14
                                    onPaint: {
                                        var ctx = getContext("2d");
                                        ctx.clearRect(0, 0, width, height);
                                        ctx.strokeStyle = "#E6FFFFFF";
                                        ctx.lineWidth = 1.4;
                                        ctx.beginPath();
                                        ctx.moveTo(1, 7);
                                        ctx.quadraticCurveTo(9, 1, 17, 7);
                                        ctx.quadraticCurveTo(9, 13, 1, 7);
                                        ctx.stroke();
                                        ctx.beginPath();
                                        ctx.arc(9, 7, 2.3, 0, Math.PI * 2);
                                        ctx.stroke();
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.showPassword = !root.showPassword
                                }
                            }
                        }
                    }

                    // Circular '>' submit button
                    Item {
                        width: 46
                        height: 46

                        ThinBlurGlass {
                            anchors.fill: parent
                            sourceLayer: bgLayer
                            rootContainer: win.contentItem
                            glassRadius: 23
                            tintColor: submitMouse.containsMouse ? Qt.rgba(0.85, 0.89, 0.94, 0.36) : Qt.rgba(0.75, 0.80, 0.86, 0.24)
                            borderColor: Qt.rgba(1, 1, 1, 0.38)
                        }

                        Canvas {
                            anchors.centerIn: parent
                            width: 14; height: 14
                            visible: !root.busy
                            onPaint: {
                                var ctx = getContext("2d");
                                ctx.clearRect(0, 0, width, height);
                                ctx.strokeStyle = "#FFFFFF";
                                ctx.lineWidth = 1.8;
                                ctx.lineCap = "round";
                                ctx.lineJoin = "round";
                                ctx.beginPath();
                                ctx.moveTo(4, 2); ctx.lineTo(10, 7); ctx.lineTo(4, 12);
                                ctx.stroke();
                            }
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: root.busy
                            text: "…"
                            color: "#FFFFFF"
                            font.pixelSize: 16
                            font.weight: Font.DemiBold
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

                // Status / error message below password pill
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    visible: root.errorText.length > 0 || root.busy
                    text: root.errorText.length > 0 ? root.errorText : "Signing in…"
                    color: root.errorText.length > 0 ? "#FFD2D2" : "#E6FFFFFF"
                    font.family: root.uiFont
                    font.pixelSize: 13
                    font.weight: Font.Medium
                    style: Text.Raised
                    styleColor: "#40000000"
                }
            }

            // Bottom-center Cancel pill (when password prompt is open)
            Item {
                visible: win.isPrimary && root.unlockOpen
                anchors.bottom: parent.bottom
                anchors.bottomMargin: Math.max(30, win.height * 0.045)
                anchors.horizontalCenter: parent.horizontalCenter
                width: 112
                height: 44
                opacity: win.enterProgress

                ThinBlurGlass {
                    anchors.fill: parent
                    sourceLayer: bgLayer
                    rootContainer: win.contentItem
                    glassRadius: 22
                    tintColor: cancelMouse.containsMouse ? Qt.rgba(0.85, 0.89, 0.94, 0.34) : Qt.rgba(0.80, 0.85, 0.90, 0.24)
                    borderColor: Qt.rgba(1, 1, 1, 0.34)
                }

                Text {
                    anchors.centerIn: parent
                    text: "Cancel"
                    color: "#FFFFFF"
                    font.family: root.uiFont
                    font.pixelSize: 14
                    font.weight: Font.Medium
                    style: Text.Raised
                    styleColor: "#30000000"
                }

                MouseArea {
                    id: cancelMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        passField.text = "";
                        root.errorText = "";
                        root.userMenuOpen = false;
                        root.unlockOpen = false;
                    }
                }
            }

            // IDLE BOTTOM-CENTER USER PILL (shown before user clicks / presses a key)
            Column {
                id: idleBottomArea
                visible: win.isPrimary && opacity > 0.01
                opacity: root.unlockOpen ? 0 : win.enterProgress
                anchors.bottom: parent.bottom
                anchors.bottomMargin: Math.max(34, win.height * 0.055)
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 12

                Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                Item {
                    id: userPill
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.max(216, userRow.implicitWidth + 36)
                    height: 54

                    ThinBlurGlass {
                        anchors.fill: parent
                        sourceLayer: bgLayer
                        rootContainer: win.contentItem
                        glassRadius: 27
                        tintColor: userPillMouse.containsMouse ? Qt.rgba(0.85, 0.89, 0.94, 0.34) : Qt.rgba(0.82, 0.86, 0.91, 0.26)
                        borderColor: Qt.rgba(1, 1, 1, 0.36)
                    }

                    Row {
                        id: userRow
                        anchors.centerIn: parent
                        spacing: 12

                        Rectangle {
                            width: 34
                            height: 34
                            radius: 17
                            anchors.verticalCenter: parent.verticalCenter
                            color: "#88FFFFFF"

                            Canvas {
                                anchors.fill: parent
                                onPaint: {
                                    var ctx = getContext("2d");
                                    ctx.clearRect(0, 0, width, height);
                                    ctx.fillStyle = "#5B6472";
                                    ctx.beginPath();
                                    ctx.arc(17, 13, 5.5, 0, Math.PI * 2);
                                    ctx.fill();
                                    ctx.beginPath();
                                    ctx.arc(17, 29, 10, Math.PI * 1.15, Math.PI * 1.85);
                                    ctx.fill();
                                }
                            }
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.selectedUser.trim().length ? root.selectedUser.trim() : "Select user"
                            color: "#1B212A"
                            font.family: root.uiFont
                            font.pixelSize: 16
                            font.weight: Font.Medium
                        }

                        Canvas {
                            width: 12; height: 12
                            anchors.verticalCenter: parent.verticalCenter
                            onPaint: {
                                var ctx = getContext("2d");
                                ctx.clearRect(0, 0, width, height);
                                ctx.strokeStyle = "#323A45";
                                ctx.lineWidth = 1.6;
                                ctx.lineCap = "round";
                                ctx.lineJoin = "round";
                                ctx.beginPath();
                                ctx.moveTo(2, 4); ctx.lineTo(6, 8); ctx.lineTo(10, 4);
                                ctx.stroke();
                            }
                        }
                    }

                    MouseArea {
                        id: userPillMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.unlockOpen = true
                    }
                }

                Column {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 2

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "Swipe or press any key to unlock"
                        color: "#E6FFFFFF"
                        font.family: root.uiFont
                        font.pixelSize: 12
                        font.weight: Font.Normal
                        style: Text.Raised
                        styleColor: "#40000000"
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: root.passwordless ? "Guest" : "Password"
                        color: "#CCFFFFFF"
                        font.family: root.uiFont
                        font.pixelSize: 11
                        font.weight: Font.Medium
                        style: Text.Raised
                        styleColor: "#40000000"
                    }
                }
            }

            // Bottom-right Power Menu popover
            Item {
                visible: win.isPrimary && root.powerMenuOpen
                anchors.right: parent.right
                anchors.bottom: powerBtn.top
                anchors.rightMargin: 24
                anchors.bottomMargin: 10
                width: 156
                height: 86

                ThinBlurGlass {
                    anchors.fill: parent
                    sourceLayer: bgLayer
                    rootContainer: win.contentItem
                    glassRadius: 18
                    tintColor: Qt.rgba(0.14, 0.17, 0.22, 0.56)
                }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 8
                    spacing: 4

                    Repeater {
                        model: [
                            { label: "Restart", command: ["systemctl", "reboot"] },
                            { label: "Shut down", command: ["systemctl", "poweroff"] }
                        ]
                        delegate: Rectangle {
                            id: powerActionItem
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 11
                            color: pItemMouse.containsMouse ? "#30FFFFFF" : "transparent"

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.left: parent.left
                                anchors.leftMargin: 12
                                text: powerActionItem.modelData.label
                                color: "#FFFFFF"
                                font.family: root.uiFont
                                font.pixelSize: 13
                                font.weight: Font.Medium
                            }

                            MouseArea {
                                id: pItemMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.powerMenuOpen = false;
                                    powerProc.command = powerActionItem.modelData.command;
                                    powerProc.running = true;
                                }
                            }
                        }
                    }
                }
            }

            // Bottom-right circular thin-blur Power Button
            Item {
                id: powerBtn
                visible: win.isPrimary
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.rightMargin: 24
                anchors.bottomMargin: 22
                width: 42
                height: 42
                opacity: win.enterProgress

                ThinBlurGlass {
                    anchors.fill: parent
                    sourceLayer: bgLayer
                    rootContainer: win.contentItem
                    glassRadius: 21
                    tintColor: powerBtnMouse.containsMouse ? Qt.rgba(0.24, 0.27, 0.33, 0.50) : Qt.rgba(0.16, 0.19, 0.24, 0.36)
                    borderColor: Qt.rgba(1, 1, 1, 0.30)
                }

                Canvas {
                    anchors.centerIn: parent
                    width: 18
                    height: 18
                    onPaint: {
                        var ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);
                        ctx.strokeStyle = "#E6FFFFFF";
                        ctx.lineWidth = 1.6;
                        ctx.lineCap = "round";
                        ctx.beginPath();
                        ctx.arc(9, 9.5, 5.5, -Math.PI * 0.28, Math.PI * 1.28);
                        ctx.stroke();
                        ctx.beginPath();
                        ctx.moveTo(9, 2.5);
                        ctx.lineTo(9, 8.5);
                        ctx.stroke();
                    }
                }

                MouseArea {
                    id: powerBtnMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.powerMenuOpen = !root.powerMenuOpen
                }
            }
        }
    }
}
