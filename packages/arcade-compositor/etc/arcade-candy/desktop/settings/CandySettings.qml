import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../components"

// Arcade Candy Settings Application (Theme, Wallpaper, Lockscreen, Dock, Animations & Desktop)
PanelWindow {
    id: settingsWin
    required property var shellRoot
    required property var targetScreen
    required property bool isPrimary
    required property var addWallpaperProc

    property int activeTab: 0 // 0: Appearance, 1: Wallpaper, 2: Dock, 3: Animations & Desktop

    visible: isPrimary && settingsCard.opacity > 0.01
    screen: targetScreen
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: shellRoot.settingsOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }

    MouseArea {
        anchors.fill: parent
        onClicked: shellRoot.settingsOpen = false
    }

    Item {
        id: settingsCard
        anchors.centerIn: parent
        width: 840
        height: 560
        scale: shellRoot.settingsOpen ? 1.0 : 0.92
        opacity: shellRoot.settingsOpen ? 1.0 : 0.0

        Behavior on scale { NumberAnimation { duration: Math.round(240 * shellRoot.animScale); easing.type: Easing.OutQuint } }
        Behavior on opacity { NumberAnimation { duration: Math.round(180 * shellRoot.animScale); easing.type: Easing.OutCubic } }

        Keys.onEscapePressed: shellRoot.settingsOpen = false

        // Outer shadow halo
        Rectangle {
            anchors.fill: parent
            anchors.margins: -1
            radius: 25
            color: "transparent"
            border.width: 2
            border.color: shellRoot.isDarkTheme ? "#45000000" : "#1A000000"
        }

        Rectangle {
            anchors.fill: parent
            radius: 24
            color: shellRoot.themeSurfaceSolid
            border.width: 1
            border.color: shellRoot.themeRim
            clip: true

            MouseArea {
                anchors.fill: parent
                onPressed: mouse => mouse.accepted = true
            }

            RowLayout {
                anchors.fill: parent
                spacing: 0

                // LEFT SIDEBAR
                Rectangle {
                    Layout.preferredWidth: 224
                    Layout.fillHeight: true
                    color: shellRoot.isDarkTheme ? "#14FFFFFF" : "#08000000"

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 16
                        spacing: 14

                        // Title + Close
                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                Layout.fillWidth: true
                                text: "Candy Settings"
                                color: shellRoot.themeTextPrimary
                                font.family: shellRoot.uiFont
                                font.pixelSize: 15
                                font.weight: Font.Bold
                            }
                            Rectangle {
                                width: 26; height: 26; radius: 13
                                color: closeSetM.containsMouse ? shellRoot.themePillHover : shellRoot.themePillBg
                                VectorIcon {
                                    anchors.centerIn: parent
                                    iconSize: 12
                                    strokeColor: shellRoot.themeTextMuted
                                    svgPath: "M18 6 L6 18 M6 6 L18 18"
                                }
                                MouseArea {
                                    id: closeSetM
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: shellRoot.settingsOpen = false
                                }
                            }
                        }

                        // User Profile Pill
                        Rectangle {
                            Layout.fillWidth: true
                            height: 52
                            radius: 14
                            color: shellRoot.themePillBg
                            border.width: 1
                            border.color: shellRoot.themeRim

                            Row {
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.left: parent.left
                                anchors.leftMargin: 10
                                spacing: 10

                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 34; height: 34; radius: 17
                                    color: shellRoot.themeAccentSoft
                                    border.width: 1.5
                                    border.color: shellRoot.themeAccent

                                    Image {
                                        id: setAvatarImg
                                        anchors.fill: parent
                                        anchors.margins: 2
                                        source: shellRoot.userAvatarPath ? ("file://" + shellRoot.userAvatarPath) : ""
                                        fillMode: Image.PreserveAspectCrop
                                        smooth: true
                                        visible: false
                                    }
                                    Rectangle {
                                        id: setAvatarMask
                                        anchors.fill: setAvatarImg
                                        radius: width / 2
                                        visible: false
                                        layer.enabled: true
                                    }
                                    MultiEffect {
                                        anchors.fill: setAvatarImg
                                        source: setAvatarImg
                                        maskEnabled: true
                                        maskSource: setAvatarMask
                                        visible: shellRoot.userAvatarPath !== "" && setAvatarImg.status === Image.Ready
                                    }
                                    Text {
                                        anchors.centerIn: parent
                                        visible: shellRoot.userAvatarPath === "" || setAvatarImg.status !== Image.Ready
                                        text: (shellRoot.currentUser || "A").charAt(0).toUpperCase()
                                        color: shellRoot.themeAccent
                                        font.family: shellRoot.uiFont
                                        font.pixelSize: 14
                                        font.weight: Font.Bold
                                    }
                                }

                                Column {
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 1
                                    Text {
                                        text: shellRoot.currentUser
                                        color: shellRoot.themeTextPrimary
                                        font.family: shellRoot.uiFont
                                        font.pixelSize: 13
                                        font.weight: Font.SemiBold
                                    }
                                    Text {
                                        text: "Arcade Candy"
                                        color: shellRoot.themeTextMuted
                                        font.family: shellRoot.uiFont
                                        font.pixelSize: 10
                                    }
                                }
                            }
                        }

                        // Category Tabs
                        Column {
                            Layout.fillWidth: true
                            spacing: 6

                            Repeater {
                                model: [
                                    { idx: 0, label: "Appearance", svg: "M12 2 A10 10 0 0 0 12 22 A2 2 0 0 0 14 20 L14 19 A2 2 0 0 1 16 17 L18 17 A4 4 0 0 0 22 13 A10 10 0 0 0 12 2 Z" },
                                    { idx: 1, label: "Wallpaper", svg: "M4 5 L20 5 L20 19 L4 19 Z M8.5 10 A1.5 1.5 0 1 0 8.5 10.01 M20 15 L15 10 L5 19" },
                                    { idx: 2, label: "Dock", svg: "M4 5 L20 5 L20 19 L4 19 Z M4 15 L20 15" },
                                    { idx: 3, label: "Animations & Desktop", svg: "M13 2 L3 14 L12 14 L11 22 L21 10 L12 10 Z" }
                                ]
                                delegate: Rectangle {
                                    required property var modelData
                                    readonly property bool active: settingsWin.activeTab === modelData.idx
                                    width: parent.width
                                    height: 38
                                    radius: 12
                                    color: active ? shellRoot.themeAccentSoft : (sideTabM.containsMouse ? shellRoot.themePillHover : "transparent")
                                    border.width: active ? 1 : 0
                                    border.color: shellRoot.themeAccent

                                    Row {
                                        anchors.verticalCenter: parent.verticalCenter
                                        anchors.left: parent.left
                                        anchors.leftMargin: 12
                                        spacing: 10

                                        VectorIcon {
                                            anchors.verticalCenter: parent.verticalCenter
                                            iconSize: 16
                                            strokeColor: active ? shellRoot.themeAccent : shellRoot.themeTextMuted
                                            svgPath: modelData.svg
                                        }

                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: modelData.label
                                            color: active ? shellRoot.themeTextPrimary : shellRoot.themeTextMuted
                                            font.family: shellRoot.uiFont
                                            font.pixelSize: 12
                                            font.weight: active ? Font.SemiBold : Font.Medium
                                        }
                                    }

                                    MouseArea {
                                        id: sideTabM
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: settingsWin.activeTab = modelData.idx
                                    }
                                }
                            }
                        }

                        Item { Layout.fillHeight: true }
                    }
                }

                // Vertical Divider
                Rectangle {
                    Layout.preferredWidth: 1
                    Layout.fillHeight: true
                    color: shellRoot.themeRim
                }

                // RIGHT CONTENT PANE
                Flickable {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    contentWidth: width
                    contentHeight: contentCol.implicitHeight + 40
                    clip: true

                    Column {
                        id: contentCol
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.margins: 24
                        spacing: 18

                        // TAB 0: APPEARANCE & THEME
                        Column {
                            visible: settingsWin.activeTab === 0
                            width: parent.width
                            spacing: 16

                            Text {
                                text: "Appearance & Theme"
                                color: shellRoot.themeTextPrimary
                                font.family: shellRoot.uiFont
                                font.pixelSize: 18
                                font.weight: Font.Bold
                            }

                            // Light / Dark Mode
                            Column {
                                width: parent.width
                                spacing: 8
                                Text {
                                    text: "COLOR SCHEME"
                                    color: shellRoot.themeTextMuted
                                    font.family: shellRoot.uiFont
                                    font.pixelSize: 10
                                    font.weight: Font.Bold
                                    font.letterSpacing: 0.8
                                }
                                Row {
                                    spacing: 10
                                    Repeater {
                                        model: [
                                            { label: "Light Mode", dark: false },
                                            { label: "Dark Mode", dark: true }
                                        ]
                                        delegate: Rectangle {
                                            required property var modelData
                                            readonly property bool active: shellRoot.isDarkTheme === modelData.dark
                                            width: 140; height: 38; radius: 12
                                            color: active ? shellRoot.themeAccentSoft : shellRoot.themePillBg
                                            border.width: 1
                                            border.color: active ? shellRoot.themeAccent : shellRoot.themeRim
                                            Text {
                                                anchors.centerIn: parent
                                                text: modelData.label
                                                color: shellRoot.themeTextPrimary
                                                font.family: shellRoot.uiFont
                                                font.pixelSize: 12
                                                font.weight: Font.SemiBold
                                            }
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: shellRoot.setLightDarkMode(modelData.dark)
                                            }
                                        }
                                    }
                                }
                            }

                            // Dynamic vs Custom Palette
                            Column {
                                width: parent.width
                                spacing: 8
                                Text {
                                    text: "ACCENT PALETTE"
                                    color: shellRoot.themeTextMuted
                                    font.family: shellRoot.uiFont
                                    font.pixelSize: 10
                                    font.weight: Font.Bold
                                    font.letterSpacing: 0.8
                                }
                                Row {
                                    spacing: 10
                                    Rectangle {
                                        width: 170; height: 38; radius: 12
                                        color: shellRoot.dynamicTheme ? shellRoot.themeAccentSoft : shellRoot.themePillBg
                                        border.width: 1
                                        border.color: shellRoot.dynamicTheme ? shellRoot.themeAccent : shellRoot.themeRim
                                        Text {
                                            anchors.centerIn: parent
                                            text: "Dynamic (Wallpaper)"
                                            color: shellRoot.themeTextPrimary
                                            font.family: shellRoot.uiFont
                                            font.pixelSize: 12
                                            font.weight: Font.SemiBold
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                shellRoot.dynamicTheme = true;
                                                shellRoot.updateAdaptiveTheme(shellRoot.activeWallpaper);
                                            }
                                        }
                                    }
                                    Rectangle {
                                        width: 140; height: 38; radius: 12
                                        color: !shellRoot.dynamicTheme ? shellRoot.themeAccentSoft : shellRoot.themePillBg
                                        border.width: 1
                                        border.color: !shellRoot.dynamicTheme ? shellRoot.themeAccent : shellRoot.themeRim
                                        Text {
                                            anchors.centerIn: parent
                                            text: "Custom Accent"
                                            color: shellRoot.themeTextPrimary
                                            font.family: shellRoot.uiFont
                                            font.pixelSize: 12
                                            font.weight: Font.SemiBold
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: shellRoot.setCustomAccentHue(shellRoot.customHue)
                                        }
                                    }
                                }
                            }

                            // Accent Swatches
                            Row {
                                spacing: 14
                                Repeater {
                                    model: [
                                        { hue: 38, hex: "#F59E0B" },
                                        { hue: 198, hex: "#38BDF8" },
                                        { hue: 270, hex: "#A855F7" },
                                        { hue: 330, hex: "#EC4899" },
                                        { hue: 156, hex: "#34D399" },
                                        { hue: 0, hex: "#F87171" },
                                        { hue: 215, hex: "#94A3B8" }
                                    ]
                                    delegate: Rectangle {
                                        required property var modelData
                                        readonly property bool isCurrent: !shellRoot.dynamicTheme && Math.abs(shellRoot.customHue - modelData.hue) < 8
                                        width: 32; height: 32; radius: 16
                                        color: modelData.hex
                                        border.width: isCurrent ? 3 : 1
                                        border.color: isCurrent ? "#FFFFFF" : shellRoot.themeRim
                                        scale: setSwatchM.containsMouse ? 1.12 : 1.0
                                        Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                                        MouseArea {
                                            id: setSwatchM
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: shellRoot.setCustomAccentHue(modelData.hue)
                                        }
                                    }
                                }
                            }

                            // Custom Hue Slider
                            Item {
                                width: parent.width
                                height: 28
                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width
                                    height: 14
                                    radius: 7
                                    border.width: 1
                                    border.color: shellRoot.themeRim
                                    gradient: Gradient {
                                        orientation: Gradient.Horizontal
                                        GradientStop { position: 0.00; color: "#EF4444" }
                                        GradientStop { position: 0.17; color: "#F59E0B" }
                                        GradientStop { position: 0.33; color: "#22C55E" }
                                        GradientStop { position: 0.50; color: "#06B6D4" }
                                        GradientStop { position: 0.67; color: "#3B82F6" }
                                        GradientStop { position: 0.83; color: "#A855F7" }
                                        GradientStop { position: 1.00; color: "#EC4899" }
                                    }
                                }
                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 22; height: 22; radius: 11
                                    x: Math.max(0, Math.min(parent.width - width, (shellRoot.customHue / 360.0) * (parent.width - width)))
                                    color: shellRoot.themeAccent
                                    border.width: 2.5
                                    border.color: "#FFFFFF"
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: mouse => shellRoot.setCustomAccentHue((mouse.x / width) * 360.0)
                                    onPositionChanged: mouse => {
                                        if (pressed)
                                            shellRoot.setCustomAccentHue((mouse.x / width) * 360.0);
                                    }
                                }
                            }
                        }

                        // TAB 1: WALLPAPER & LOCKSCREEN
                        Column {
                            visible: settingsWin.activeTab === 1
                            width: parent.width
                            spacing: 16

                            RowLayout {
                                width: parent.width
                                Text {
                                    Layout.fillWidth: true
                                    text: "Wallpaper & Lockscreen"
                                    color: shellRoot.themeTextPrimary
                                    font.family: shellRoot.uiFont
                                    font.pixelSize: 18
                                    font.weight: Font.Bold
                                }
                                Rectangle {
                                    height: 30
                                    width: addSetWpLbl.implicitWidth + 24
                                    radius: 15
                                    color: shellRoot.themeAccentSoft
                                    border.width: 1
                                    border.color: shellRoot.themeAccent
                                    Text {
                                        id: addSetWpLbl
                                        anchors.centerIn: parent
                                        text: shellRoot.wallpaperTarget === "lockscreen" ? "+ Add Lockscreen" : "+ Add Wallpaper"
                                        color: shellRoot.themeTextPrimary
                                        font.family: shellRoot.uiFont
                                        font.pixelSize: 11
                                        font.weight: Font.SemiBold
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (!addWallpaperProc.running)
                                                addWallpaperProc.running = true;
                                        }
                                    }
                                }
                            }

                            // Target Toggle
                            Row {
                                spacing: 8
                                Repeater {
                                    model: [
                                        { id: "desktop", label: "Desktop Wallpaper" },
                                        { id: "lockscreen", label: "Lockscreen Wallpaper" }
                                    ]
                                    delegate: Rectangle {
                                        required property var modelData
                                        readonly property bool active: shellRoot.wallpaperTarget === modelData.id
                                        height: 32
                                        width: wpTabL.implicitWidth + 24
                                        radius: 16
                                        color: active ? shellRoot.themeAccentSoft : shellRoot.themePillBg
                                        border.width: 1
                                        border.color: active ? shellRoot.themeAccent : shellRoot.themeRim
                                        Text {
                                            id: wpTabL
                                            anchors.centerIn: parent
                                            text: modelData.label
                                            color: shellRoot.themeTextPrimary
                                            font.family: shellRoot.uiFont
                                            font.pixelSize: 12
                                            font.weight: Font.SemiBold
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: shellRoot.wallpaperTarget = modelData.id
                                        }
                                    }
                                }
                            }

                            Grid {
                                width: parent.width
                                columns: 3
                                columnSpacing: 12
                                rowSpacing: 12

                                // Theme Auto / Unsplash Default tile
                                Rectangle {
                                    readonly property bool isLock: shellRoot.wallpaperTarget === "lockscreen"
                                    readonly property bool active: isLock ? (shellRoot.activeLockWallpaper === "unsplash") : !shellRoot.hasCustomWallpaper
                                    width: (contentCol.width - 24) / 3
                                    height: 100
                                    radius: 14
                                    color: active ? shellRoot.themeAccentSoft : shellRoot.themePillBg
                                    border.width: active ? 2 : 1
                                    border.color: active ? shellRoot.themeAccent : shellRoot.themeRim

                                    Column {
                                        anchors.centerIn: parent
                                        spacing: 6
                                        VectorIcon {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            iconSize: 22
                                            strokeColor: shellRoot.themeAccent
                                            svgPath: parent.parent.isLock
                                                ? "M12 2 A10 10 0 1 0 12 22 A10 10 0 1 0 12 2 M2 12 L22 12"
                                                : "M12 3 A9 9 0 1 0 12 21 A9 9 0 1 0 12 3 M12 7 L12 12 L15 15"
                                        }
                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            text: parent.parent.isLock ? "Unsplash Default" : "Theme Auto"
                                            color: shellRoot.themeTextPrimary
                                            font.family: shellRoot.uiFont
                                            font.pixelSize: 11
                                            font.weight: Font.SemiBold
                                        }
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (shellRoot.wallpaperTarget === "lockscreen")
                                                shellRoot.setLockWallpaper("unsplash");
                                            else
                                                shellRoot.resetDesktopWallpaper();
                                        }
                                    }
                                }

                                Repeater {
                                    model: shellRoot.wallpapers
                                    delegate: Rectangle {
                                        required property var modelData
                                        readonly property bool isLock: shellRoot.wallpaperTarget === "lockscreen"
                                        readonly property bool active: isLock
                                            ? (modelData.path === shellRoot.activeLockWallpaper)
                                            : (shellRoot.hasCustomWallpaper && modelData.path === shellRoot.activeWallpaper)
                                        width: (contentCol.width - 24) / 3
                                        height: 100
                                        radius: 14
                                        color: shellRoot.themePillBg
                                        clip: true

                                        Image {
                                            anchors.fill: parent
                                            anchors.margins: 3
                                            source: "file://" + modelData.path
                                            fillMode: Image.PreserveAspectCrop
                                            asynchronous: true
                                        }
                                        Rectangle {
                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            anchors.bottom: parent.bottom
                                            anchors.margins: 3
                                            height: 22
                                            color: "#BA100C10"
                                            Text {
                                                anchors.centerIn: parent
                                                width: parent.width - 10
                                                elide: Text.ElideRight
                                                horizontalAlignment: Text.AlignHCenter
                                                text: modelData.name
                                                color: "#F8FAFC"
                                                font.family: shellRoot.uiFont
                                                font.pixelSize: 10
                                            }
                                        }
                                        Rectangle {
                                            anchors.fill: parent
                                            radius: 14
                                            color: "transparent"
                                            border.width: active ? 2.5 : 1
                                            border.color: active ? shellRoot.themeAccent : shellRoot.themeRim
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                if (shellRoot.wallpaperTarget === "lockscreen")
                                                    shellRoot.setLockWallpaper(modelData.path);
                                                else
                                                    shellRoot.setWallpaper(modelData.path);
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // TAB 2: DOCK
                        Column {
                            visible: settingsWin.activeTab === 2
                            width: parent.width
                            spacing: 16

                            RowLayout {
                                width: parent.width
                                Text {
                                    Layout.fillWidth: true
                                    text: "Dock Customization"
                                    color: shellRoot.themeTextPrimary
                                    font.family: shellRoot.uiFont
                                    font.pixelSize: 18
                                    font.weight: Font.Bold
                                }
                                Rectangle {
                                    height: 28; width: 92; radius: 14
                                    color: shellRoot.themePillBg
                                    border.width: 1; border.color: shellRoot.themeRim
                                    Text {
                                        anchors.centerIn: parent
                                        text: "Reset Defaults"
                                        color: shellRoot.themeTextMuted
                                        font.family: shellRoot.uiFont
                                        font.pixelSize: 11
                                        font.weight: Font.Medium
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            shellRoot.dockAlign = "center";
                                            shellRoot.dockWidthMode = "fit";
                                            shellRoot.dockVisibility = "dodge";
                                            shellRoot.dockTranslucent = true;
                                            shellRoot.dockFloating = false;
                                            shellRoot.dockMagnify = true;
                                            shellRoot.dockIconSize = 48;
                                        }
                                    }
                                }
                            }

                            // Visibility
                            Column {
                                width: parent.width
                                spacing: 8
                                Text {
                                    text: "VISIBILITY"
                                    color: shellRoot.themeTextMuted
                                    font.family: shellRoot.uiFont
                                    font.pixelSize: 10
                                    font.weight: Font.Bold
                                    font.letterSpacing: 0.8
                                }
                                Grid {
                                    width: parent.width
                                    columns: 2
                                    columnSpacing: 10
                                    rowSpacing: 10
                                    Repeater {
                                        model: [
                                            { id: "always", label: "Always visible" },
                                            { id: "autohide", label: "Auto hide" },
                                            { id: "dodge", label: "Dodge windows" },
                                            { id: "below", label: "Windows go below" }
                                        ]
                                        delegate: Rectangle {
                                            required property var modelData
                                            readonly property bool active: shellRoot.dockVisibility === modelData.id
                                            width: (contentCol.width - 10) / 2
                                            height: 36
                                            radius: 12
                                            color: active ? shellRoot.themeAccentSoft : shellRoot.themePillBg
                                            border.width: 1
                                            border.color: active ? shellRoot.themeAccent : shellRoot.themeRim
                                            Text {
                                                anchors.centerIn: parent
                                                text: modelData.label
                                                color: shellRoot.themeTextPrimary
                                                font.family: shellRoot.uiFont
                                                font.pixelSize: 12
                                                font.weight: active ? Font.SemiBold : Font.Medium
                                            }
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: shellRoot.dockVisibility = modelData.id
                                            }
                                        }
                                    }
                                }
                            }

                            // Dock Options Grid
                            Grid {
                                width: parent.width
                                columns: 3
                                columnSpacing: 10
                                rowSpacing: 10
                                Repeater {
                                    model: [
                                        { title: "Alignment", val: shellRoot.dockAlign === "center" ? "Center" : (shellRoot.dockAlign === "left" ? "Left" : "Right"), key: "align", active: true },
                                        { title: "Width", val: shellRoot.dockWidthMode === "fit" ? "Fit Content" : "Fill Width", key: "width", active: shellRoot.dockWidthMode === "fill" },
                                        { title: "Style", val: shellRoot.dockFloating ? "Floating" : "Merged", key: "float", active: !shellRoot.dockFloating },
                                        { title: "Opacity", val: shellRoot.dockTranslucent ? "Translucent" : "Solid", key: "opacity", active: shellRoot.dockTranslucent },
                                        { title: "Magnify", val: shellRoot.dockMagnify ? "Dynamic" : "Standard", key: "magnify", active: shellRoot.dockMagnify }
                                    ]
                                    delegate: Rectangle {
                                        required property var modelData
                                        width: (contentCol.width - 20) / 3
                                        height: 54
                                        radius: 12
                                        color: modelData.active ? shellRoot.themeAccentSoft : shellRoot.themePillBg
                                        border.width: 1
                                        border.color: modelData.active ? shellRoot.themeAccent : shellRoot.themeRim
                                        Column {
                                            anchors.centerIn: parent
                                            spacing: 2
                                            Text {
                                                anchors.horizontalCenter: parent.horizontalCenter
                                                text: modelData.title
                                                color: shellRoot.themeTextMuted
                                                font.family: shellRoot.uiFont
                                                font.pixelSize: 10
                                            }
                                            Text {
                                                anchors.horizontalCenter: parent.horizontalCenter
                                                text: modelData.val
                                                color: shellRoot.themeTextPrimary
                                                font.family: shellRoot.uiFont
                                                font.pixelSize: 12
                                                font.weight: Font.SemiBold
                                            }
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                const k = modelData.key;
                                                if (k === "align") shellRoot.dockAlign = shellRoot.dockAlign === "center" ? "left" : (shellRoot.dockAlign === "left" ? "right" : "center");
                                                else if (k === "width") shellRoot.dockWidthMode = shellRoot.dockWidthMode === "fit" ? "fill" : "fit";
                                                else if (k === "float") shellRoot.dockFloating = !shellRoot.dockFloating;
                                                else if (k === "opacity") shellRoot.dockTranslucent = !shellRoot.dockTranslucent;
                                                else if (k === "magnify") shellRoot.dockMagnify = !shellRoot.dockMagnify;
                                            }
                                        }
                                    }
                                }
                            }

                            // Dock Icon Size
                            RowLayout {
                                width: parent.width
                                Text {
                                    Layout.fillWidth: true
                                    text: "Dock Icon Size"
                                    color: shellRoot.themeTextPrimary
                                    font.family: shellRoot.uiFont
                                    font.pixelSize: 13
                                    font.weight: Font.Medium
                                }
                                Rectangle {
                                    width: 32; height: 28; radius: 9; color: shellRoot.themePillBg; border.width: 1; border.color: shellRoot.themeRim
                                    Text { anchors.centerIn: parent; text: "−"; color: shellRoot.themeTextPrimary; font.pixelSize: 14; font.weight: Font.Bold }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: shellRoot.dockIconSize = Math.max(36, shellRoot.dockIconSize - 4) }
                                }
                                Text {
                                    width: 36; horizontalAlignment: Text.AlignHCenter
                                    text: shellRoot.dockIconSize
                                    color: shellRoot.themeTextPrimary; font.family: shellRoot.uiFont; font.pixelSize: 13; font.weight: Font.SemiBold
                                }
                                Rectangle {
                                    width: 32; height: 28; radius: 9; color: shellRoot.themePillBg; border.width: 1; border.color: shellRoot.themeRim
                                    Text { anchors.centerIn: parent; text: "+"; color: shellRoot.themeTextPrimary; font.pixelSize: 14; font.weight: Font.Bold }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: shellRoot.dockIconSize = Math.min(68, shellRoot.dockIconSize + 4) }
                                }
                            }
                        }

                        // TAB 3: ANIMATIONS & DESKTOP
                        Column {
                            visible: settingsWin.activeTab === 3
                            width: parent.width
                            spacing: 16

                            Text {
                                text: "Animations & Desktop"
                                color: shellRoot.themeTextPrimary
                                font.family: shellRoot.uiFont
                                font.pixelSize: 18
                                font.weight: Font.Bold
                            }

                            // Animation Speed
                            Column {
                                width: parent.width
                                spacing: 8
                                Text {
                                    text: "ANIMATION SPEED"
                                    color: shellRoot.themeTextMuted
                                    font.family: shellRoot.uiFont
                                    font.pixelSize: 10
                                    font.weight: Font.Bold
                                    font.letterSpacing: 0.8
                                }
                                Row {
                                    spacing: 8
                                    Repeater {
                                        model: [
                                            { label: "Instant (0x)", val: 0.0 },
                                            { label: "Fast (0.6x)", val: 0.6 },
                                            { label: "Normal (1.0x)", val: 1.0 },
                                            { label: "Relaxed (1.5x)", val: 1.5 }
                                        ]
                                        delegate: Rectangle {
                                            required property var modelData
                                            readonly property bool active: Math.abs(shellRoot.animScale - modelData.val) < 0.05
                                            width: 126; height: 36; radius: 12
                                            color: active ? shellRoot.themeAccentSoft : shellRoot.themePillBg
                                            border.width: 1
                                            border.color: active ? shellRoot.themeAccent : shellRoot.themeRim
                                            Text {
                                                anchors.centerIn: parent
                                                text: modelData.label
                                                color: shellRoot.themeTextPrimary
                                                font.family: shellRoot.uiFont
                                                font.pixelSize: 11
                                                font.weight: active ? Font.SemiBold : Font.Medium
                                            }
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: shellRoot.animScale = modelData.val
                                            }
                                        }
                                    }
                                }
                            }

                            // Desktop Icon Size
                            Column {
                                width: parent.width
                                spacing: 8
                                Text {
                                    text: "DESKTOP ICON SIZE"
                                    color: shellRoot.themeTextMuted
                                    font.family: shellRoot.uiFont
                                    font.pixelSize: 10
                                    font.weight: Font.Bold
                                    font.letterSpacing: 0.8
                                }
                                Row {
                                    spacing: 8
                                    Repeater {
                                        model: [
                                            { id: "small", label: "Small" },
                                            { id: "medium", label: "Medium" },
                                            { id: "large", label: "Large" }
                                        ]
                                        delegate: Rectangle {
                                            required property var modelData
                                            readonly property bool active: shellRoot.desktopIconSizeMode === modelData.id
                                            width: 110; height: 36; radius: 12
                                            color: active ? shellRoot.themeAccentSoft : shellRoot.themePillBg
                                            border.width: 1
                                            border.color: active ? shellRoot.themeAccent : shellRoot.themeRim
                                            Text {
                                                anchors.centerIn: parent
                                                text: modelData.label
                                                color: shellRoot.themeTextPrimary
                                                font.family: shellRoot.uiFont
                                                font.pixelSize: 12
                                                font.weight: active ? Font.SemiBold : Font.Medium
                                            }
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: shellRoot.desktopIconSizeMode = modelData.id
                                            }
                                        }
                                    }
                                }
                            }

                            // Desktop Sort
                            Column {
                                width: parent.width
                                spacing: 8
                                Text {
                                    text: "DESKTOP SORT ORDER"
                                    color: shellRoot.themeTextMuted
                                    font.family: shellRoot.uiFont
                                    font.pixelSize: 10
                                    font.weight: Font.Bold
                                    font.letterSpacing: 0.8
                                }
                                Row {
                                    spacing: 8
                                    Repeater {
                                        model: [
                                            { id: "name", label: "Name" },
                                            { id: "kind", label: "Kind" },
                                            { id: "size", label: "Size" }
                                        ]
                                        delegate: Rectangle {
                                            required property var modelData
                                            readonly property bool active: shellRoot.desktopSortMode === modelData.id
                                            width: 110; height: 36; radius: 12
                                            color: active ? shellRoot.themeAccentSoft : shellRoot.themePillBg
                                            border.width: 1
                                            border.color: active ? shellRoot.themeAccent : shellRoot.themeRim
                                            Text {
                                                anchors.centerIn: parent
                                                text: modelData.label
                                                color: shellRoot.themeTextPrimary
                                                font.family: shellRoot.uiFont
                                                font.pixelSize: 12
                                                font.weight: active ? Font.SemiBold : Font.Medium
                                            }
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    shellRoot.desktopSortMode = modelData.id;
                                                    shellRoot.refreshDesktopNow();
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
        }
    }
}
