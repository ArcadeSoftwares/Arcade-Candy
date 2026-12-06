import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../components"

// KDE-Style Full System Settings with GNOME Titlebar (Minimize / Maximize / Close)
PanelWindow {
    id: settingsWin
    required property var shellRoot
    required property var targetScreen
    required property bool isPrimary
    required property var addWallpaperProc

    property string activePage: "quick"
    property string searchQuery: ""
    property bool isMaximized: false
    property real dragOffsetX: 0
    property real dragOffsetY: 0

    readonly property var allPages: [
        { id: "quick", section: "", label: "Quick Settings", svg: "M4 6 L20 6 M4 12 L20 12 M4 18 L20 18 M9 4 L9 8 M15 10 L15 14 M11 16 L11 20" },
        { id: "mouse", section: "Input & Output", label: "Mouse & Touchpad", svg: "M12 2 A6 6 0 0 0 6 8 L6 16 A6 6 0 0 0 18 16 L18 8 A6 6 0 0 0 12 2 Z M12 6 L12 10" },
        { id: "keyboard", section: "Input & Output", label: "Keyboard", svg: "M3 6 L21 6 L21 18 L3 18 Z M7 10 L8 10 M11 10 L12 10 M15 10 L16 10 M7 14 L17 14" },
        { id: "sound", section: "Input & Output", label: "Sound", svg: "M11 5 L6 9 L2 9 L2 15 L6 15 L11 19 Z M15.5 8.5 A5 5 0 0 1 15.5 15.5" },
        { id: "display", section: "Input & Output", label: "Display & Brightness", svg: "M2 4 L22 4 L22 17 L2 17 Z M8 21 L16 21 M12 17 L12 21" },
        { id: "bluetooth", section: "Connected Devices", label: "Bluetooth", svg: "M6.5 6.5 L17.5 17.5 L12 22 L12 2 L17.5 6.5 L6.5 17.5" },
        { id: "wifi", section: "Networking", label: "Wi-Fi & Internet", svg: "M5 12.55 A11 11 0 0 1 19 12.55 M8.53 16.11 A6 6 0 0 1 15.47 16.11 M12 20 L12.01 20" },
        { id: "wallpaper", section: "Appearance & Style", label: "Wallpaper", svg: "M4 5 L20 5 L20 19 L4 19 Z M8.5 10 A1.5 1.5 0 1 0 8.5 10.01 M20 15 L15 10 L5 19" },
        { id: "colors", section: "Appearance & Style", label: "Colors & Themes", svg: "M12 2 A10 10 0 0 0 12 22 A2 2 0 0 0 14 20 L14 19 A2 2 0 0 1 16 17 L18 17 A4 4 0 0 0 22 13 A10 10 0 0 0 12 2 Z" },
        { id: "dock", section: "Appearance & Style", label: "Dock", svg: "M4 5 L20 5 L20 19 L4 19 Z M4 15 L20 15" },
        { id: "animations", section: "Appearance & Style", label: "Animations", svg: "M13 2 L3 14 L12 14 L11 22 L21 10 L12 10 Z" },
        { id: "windows", section: "Apps & Windows", label: "Window Management", svg: "M3 5 L21 5 L21 19 L3 19 Z M3 9 L21 9" },
        { id: "locking", section: "Security & Privacy", label: "Screen Locking", svg: "M6 11 L18 11 L18 20 L6 20 Z M8 11 L8 7 A4 4 0 0 1 16 7 L16 11" },
        { id: "datetime", section: "Language & Time", label: "Date & Time", svg: "M12 2 A10 10 0 1 0 12 22 A10 10 0 1 0 12 2 Z M12 6 L12 12 L16 14" },
        { id: "about", section: "System", label: "About this System", svg: "M12 2 A10 10 0 1 0 12 22 A10 10 0 1 0 12 2 Z M12 16 L12 12 M12 8 L12.01 8" },
        { id: "users", section: "System", label: "Users", svg: "M20 21 L20 19 A4 4 0 0 0 16 15 L8 15 A4 4 0 0 0 4 19 L4 21 M12 11 A4 4 0 1 0 12 3 A4 4 0 1 0 12 11 Z" },
        { id: "power", section: "System", label: "Power Management", svg: "M18.36 6.64 A9 9 0 1 1 5.64 6.64 M12 2 L12 12" }
    ]

    readonly property var filteredPages: {
        const q = settingsWin.searchQuery.trim().toLowerCase();
        if (!q) return settingsWin.allPages;
        return settingsWin.allPages.filter(p =>
            p.label.toLowerCase().indexOf(q) !== -1 || p.section.toLowerCase().indexOf(q) !== -1
        );
    }

    readonly property string activePageTitle: {
        for (let i = 0; i < settingsWin.allPages.length; i++) {
            if (settingsWin.allPages[i].id === settingsWin.activePage)
                return settingsWin.allPages[i].label;
        }
        return "System Settings";
    }

    visible: isPrimary && settingsCard.opacity > 0.01
    screen: targetScreen
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: shellRoot.settingsOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }

    onVisibleChanged: {
        if (visible) {
            settingsWin.dragOffsetX = 0;
            settingsWin.dragOffsetY = 0;
        }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: shellRoot.settingsOpen = false
    }

    Item {
        id: settingsCard
        anchors.centerIn: parent
        anchors.horizontalCenterOffset: settingsWin.isMaximized ? 0 : settingsWin.dragOffsetX
        anchors.verticalCenterOffset: settingsWin.isMaximized ? 12 : settingsWin.dragOffsetY
        width: settingsWin.isMaximized ? (parent.width - 24) : Math.min(960, parent.width - 60)
        height: settingsWin.isMaximized ? (parent.height - 54) : Math.min(640, parent.height - 80)
        scale: shellRoot.settingsOpen ? 1.0 : 0.92
        opacity: shellRoot.settingsOpen ? 1.0 : 0.0

        Behavior on width { NumberAnimation { duration: Math.round(220 * shellRoot.animScale); easing.type: Easing.OutQuint } }
        Behavior on height { NumberAnimation { duration: Math.round(220 * shellRoot.animScale); easing.type: Easing.OutQuint } }
        Behavior on scale { NumberAnimation { duration: Math.round(240 * shellRoot.animScale); easing.type: Easing.OutQuint } }
        Behavior on opacity { NumberAnimation { duration: Math.round(180 * shellRoot.animScale); easing.type: Easing.OutCubic } }

        Keys.onEscapePressed: shellRoot.settingsOpen = false

        // Outer shadow halo
        Rectangle {
            anchors.fill: parent
            anchors.margins: -1
            radius: settingsWin.isMaximized ? 15 : 21
            color: "transparent"
            border.width: 2
            border.color: shellRoot.isDarkTheme ? "#45000000" : "#1A000000"
        }

        Rectangle {
            anchors.fill: parent
            radius: settingsWin.isMaximized ? 14 : 20
            color: shellRoot.themeSurfaceSolid
            border.width: 1
            border.color: shellRoot.themeRim
            clip: true

            MouseArea {
                anchors.fill: parent
                onPressed: mouse => mouse.accepted = true
            }

            ColumnLayout {
                anchors.fill: parent
                spacing: 0

                // GNOME-LIKE TITLEBAR (Drag + Title + Minimize / Maximize / Close)
                Rectangle {
                    id: titleBar
                    Layout.fillWidth: true
                    Layout.preferredHeight: 44
                    color: shellRoot.isDarkTheme ? "#16FFFFFF" : "#0A000000"

                    MouseArea {
                        id: titleDrag
                        anchors.fill: parent
                        property point pressPos: Qt.point(0, 0)
                        onPressed: mouse => {
                            pressPos = Qt.point(mouse.x, mouse.y);
                        }
                        onPositionChanged: mouse => {
                            if (pressed && !settingsWin.isMaximized) {
                                settingsWin.dragOffsetX += (mouse.x - pressPos.x);
                                settingsWin.dragOffsetY += (mouse.y - pressPos.y);
                            }
                        }
                        onDoubleClicked: settingsWin.isMaximized = !settingsWin.isMaximized
                    }

                    Text {
                        anchors.centerIn: parent
                        text: settingsWin.activePageTitle + " — System Settings"
                        color: shellRoot.themeTextPrimary
                        font.family: shellRoot.uiFont
                        font.pixelSize: 13
                        font.weight: Font.SemiBold
                    }

                    // GNOME Window Controls (Minimize, Maximize, Close)
                    Row {
                        anchors.right: parent.right
                        anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 8
                        z: 10

                        // Minimize
                        Rectangle {
                            width: 26; height: 26; radius: 13
                            color: minM.containsMouse ? shellRoot.themePillHover : shellRoot.themePillBg
                            VectorIcon {
                                anchors.centerIn: parent
                                iconSize: 12
                                strokeColor: shellRoot.themeTextPrimary
                                svgPath: "M5 12 L19 12"
                            }
                            MouseArea {
                                id: minM
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: shellRoot.settingsOpen = false
                            }
                        }

                        // Maximize / Restore
                        Rectangle {
                            width: 26; height: 26; radius: 13
                            color: maxM.containsMouse ? shellRoot.themePillHover : shellRoot.themePillBg
                            VectorIcon {
                                anchors.centerIn: parent
                                iconSize: 11
                                strokeColor: shellRoot.themeTextPrimary
                                svgPath: settingsWin.isMaximized
                                    ? "M8 4 L20 4 L20 16 M4 8 L16 8 L16 20 L4 20 Z"
                                    : "M5 5 L19 5 L19 19 L5 19 Z"
                            }
                            MouseArea {
                                id: maxM
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: settingsWin.isMaximized = !settingsWin.isMaximized
                            }
                        }

                        // Close
                        Rectangle {
                            width: 26; height: 26; radius: 13
                            color: clsM.containsMouse ? "#38FB7185" : shellRoot.themePillBg
                            VectorIcon {
                                anchors.centerIn: parent
                                iconSize: 11
                                strokeColor: clsM.containsMouse ? "#FB7185" : shellRoot.themeTextPrimary
                                svgPath: "M18 6 L6 18 M6 6 L18 18"
                            }
                            MouseArea {
                                id: clsM
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: shellRoot.settingsOpen = false
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 1
                    color: shellRoot.themeRim
                }

                // MAIN KDE TWO-PANE BODY
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 0

                    // LEFT SIDEBAR (Search + Categorized Pages)
                    Rectangle {
                        Layout.preferredWidth: 242
                        Layout.fillHeight: true
                        color: shellRoot.isDarkTheme ? "#0CFFFFFF" : "#05000000"

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 10

                            // Sidebar Search Box
                            Rectangle {
                                Layout.fillWidth: true
                                height: 34
                                radius: 10
                                color: shellRoot.themePillBg
                                border.width: 1
                                border.color: sideSearchInput.activeFocus ? shellRoot.themeAccent : shellRoot.themeRim

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 10
                                    anchors.rightMargin: 8
                                    spacing: 8

                                    VectorIcon {
                                        Layout.alignment: Qt.AlignVCenter
                                        iconSize: 13
                                        strokeColor: shellRoot.themeTextMuted
                                        svgPath: "M11 3 A8 8 0 1 0 11 19 A8 8 0 1 0 11 3 M21 21 L16.65 16.65"
                                    }

                                    TextInput {
                                        id: sideSearchInput
                                        Layout.fillWidth: true
                                        Layout.alignment: Qt.AlignVCenter
                                        color: shellRoot.themeTextPrimary
                                        font.family: shellRoot.uiFont
                                        font.pixelSize: 12
                                        text: settingsWin.searchQuery
                                        onTextChanged: settingsWin.searchQuery = text

                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: "Search..."
                                            color: shellRoot.themeTextMuted
                                            font.family: shellRoot.uiFont
                                            font.pixelSize: 12
                                            visible: parent.text.length === 0
                                        }
                                    }
                                }
                            }

                            // Scrollable Sidebar List
                            ListView {
                                id: sidebarList
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                clip: true
                                spacing: 2
                                model: settingsWin.filteredPages

                                delegate: Column {
                                    required property var modelData
                                    required property int index
                                    readonly property bool showHeader: modelData.section !== "" && (index === 0 || settingsWin.filteredPages[index - 1].section !== modelData.section)
                                    readonly property bool active: settingsWin.activePage === modelData.id
                                    width: sidebarList.width
                                    spacing: 2

                                    Text {
                                        visible: showHeader
                                        topPadding: index === 0 ? 2 : 10
                                        bottomPadding: 2
                                        leftPadding: 8
                                        text: modelData.section
                                        color: shellRoot.themeTextMuted
                                        font.family: shellRoot.uiFont
                                        font.pixelSize: 10
                                        font.weight: Font.Bold
                                    }

                                    Rectangle {
                                        width: parent.width
                                        height: 32
                                        radius: 9
                                        color: active ? shellRoot.themeAccentSoft : (sbItemM.containsMouse ? shellRoot.themePillHover : "transparent")
                                        border.width: active ? 1 : 0
                                        border.color: shellRoot.themeAccent

                                        Row {
                                            anchors.verticalCenter: parent.verticalCenter
                                            anchors.left: parent.left
                                            anchors.leftMargin: 10
                                            spacing: 10

                                            VectorIcon {
                                                anchors.verticalCenter: parent.verticalCenter
                                                iconSize: 15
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
                                            id: sbItemM
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: settingsWin.activePage = modelData.id
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: 1
                        Layout.fillHeight: true
                        color: shellRoot.themeRim
                    }

                    // RIGHT CONTENT PANE + BOTTOM BAR
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: 0

                        Flickable {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            contentWidth: width
                            contentHeight: pageCol.implicitHeight + 44
                            clip: true

                            Column {
                                id: pageCol
                                anchors.top: parent.top
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.margins: 24
                                spacing: 18

                                // 1. QUICK SETTINGS (KDE-style Overview)
                                Column {
                                    visible: settingsWin.activePage === "quick"
                                    width: parent.width
                                    spacing: 18

                                    Text {
                                        text: "Theme"
                                        color: shellRoot.themeTextMuted
                                        font.family: shellRoot.uiFont
                                        font.pixelSize: 11
                                        font.weight: Font.Bold
                                    }

                                    Row {
                                        spacing: 14
                                        Repeater {
                                            model: [
                                                { label: "Arcade Light", dark: false, dyn: true, bg: "#F4F2EE", bar: "#FFFFFF" },
                                                { label: "Arcade Dark", dark: true, dyn: true, bg: "#14161D", bar: "#1E222D" },
                                                { label: "Custom Accent", dark: shellRoot.isDarkTheme, dyn: false, bg: shellRoot.themeSurfaceSolid, bar: shellRoot.themeAccent }
                                            ]
                                            delegate: Column {
                                                required property var modelData
                                                readonly property bool active: modelData.dyn ? (shellRoot.dynamicTheme && shellRoot.isDarkTheme === modelData.dark) : !shellRoot.dynamicTheme
                                                spacing: 6
                                                Rectangle {
                                                    width: 148; height: 92; radius: 12
                                                    color: modelData.bg
                                                    border.width: active ? 2.5 : 1
                                                    border.color: active ? shellRoot.themeAccent : shellRoot.themeRim
                                                    Rectangle {
                                                        anchors.centerIn: parent
                                                        width: 100; height: 52; radius: 8
                                                        color: modelData.bar
                                                        border.width: 1; border.color: shellRoot.themeRim
                                                    }
                                                    MouseArea {
                                                        anchors.fill: parent
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: {
                                                            if (modelData.dyn) {
                                                                shellRoot.dynamicTheme = true;
                                                                shellRoot.setLightDarkMode(modelData.dark);
                                                            } else {
                                                                shellRoot.setCustomAccentHue(shellRoot.customHue);
                                                            }
                                                        }
                                                    }
                                                }
                                                Text {
                                                    anchors.horizontalCenter: parent.horizontalCenter
                                                    text: modelData.label
                                                    color: shellRoot.themeTextPrimary
                                                    font.family: shellRoot.uiFont
                                                    font.pixelSize: 11
                                                    font.weight: active ? Font.SemiBold : Font.Medium
                                                }
                                            }
                                        }
                                    }

                                    // Animation speed quick bar
                                    Row {
                                        spacing: 10
                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: "Animation speed:"
                                            color: shellRoot.themeTextPrimary
                                            font.family: shellRoot.uiFont
                                            font.pixelSize: 12
                                        }
                                        Repeater {
                                            model: [
                                                { label: "Slow", val: 1.5 },
                                                { label: "Normal", val: 1.0 },
                                                { label: "Fast", val: 0.6 },
                                                { label: "Instant", val: 0.0 }
                                            ]
                                            delegate: Rectangle {
                                                required property var modelData
                                                readonly property bool active: Math.abs(shellRoot.animScale - modelData.val) < 0.05
                                                height: 28; width: 68; radius: 9
                                                color: active ? shellRoot.themeAccentSoft : shellRoot.themePillBg
                                                border.width: 1; border.color: active ? shellRoot.themeAccent : shellRoot.themeRim
                                                Text {
                                                    anchors.centerIn: parent
                                                    text: modelData.label
                                                    color: shellRoot.themeTextPrimary
                                                    font.family: shellRoot.uiFont
                                                    font.pixelSize: 11
                                                }
                                                MouseArea {
                                                    anchors.fill: parent
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: shellRoot.animScale = modelData.val
                                                }
                                            }
                                        }
                                    }

                                    Rectangle { width: parent.width; height: 1; color: shellRoot.themeRim }

                                    Text {
                                        text: "Most used pages"
                                        color: shellRoot.themeTextMuted
                                        font.family: shellRoot.uiFont
                                        font.pixelSize: 11
                                        font.weight: Font.Bold
                                    }

                                    Grid {
                                        width: parent.width
                                        columns: 2
                                        columnSpacing: 10
                                        rowSpacing: 10
                                        Repeater {
                                            model: [
                                                { id: "wallpaper", label: "Wallpaper & Lockscreen" },
                                                { id: "dock", label: "Dock Settings" },
                                                { id: "mouse", label: "Mouse & Touchpad" },
                                                { id: "sound", label: "Sound & Volume" },
                                                { id: "wifi", label: "Wi-Fi & Internet" },
                                                { id: "power", label: "Power Management" }
                                            ]
                                            delegate: Rectangle {
                                                required property var modelData
                                                width: (pageCol.width - 10) / 2
                                                height: 38
                                                radius: 10
                                                color: qPageM.containsMouse ? shellRoot.themePillHover : shellRoot.themePillBg
                                                border.width: 1; border.color: shellRoot.themeRim
                                                Text {
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    anchors.left: parent.left
                                                    anchors.leftMargin: 12
                                                    text: modelData.label
                                                    color: shellRoot.themeTextPrimary
                                                    font.family: shellRoot.uiFont
                                                    font.pixelSize: 12
                                                    font.weight: Font.Medium
                                                }
                                                MouseArea {
                                                    id: qPageM
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: settingsWin.activePage = modelData.id
                                                }
                                            }
                                        }
                                    }
                                }

                                // 2. MOUSE & TOUCHPAD
                                Column {
                                    visible: settingsWin.activePage === "mouse"
                                    width: parent.width
                                    spacing: 14
                                    Text { text: "Mouse & Touchpad"; color: shellRoot.themeTextPrimary; font.family: shellRoot.uiFont; font.pixelSize: 17; font.weight: Font.Bold }
                                    Row {
                                        spacing: 10
                                        Repeater {
                                            model: [
                                                { label: "Natural Scroll", active: shellRoot.naturalScroll, key: "nat" },
                                                { label: "Tap to Click", active: shellRoot.tapToClick, key: "tap" }
                                            ]
                                            delegate: Rectangle {
                                                required property var modelData
                                                width: 150; height: 38; radius: 11
                                                color: modelData.active ? shellRoot.themeAccentSoft : shellRoot.themePillBg
                                                border.width: 1; border.color: modelData.active ? shellRoot.themeAccent : shellRoot.themeRim
                                                Text { anchors.centerIn: parent; text: modelData.label + ": " + (modelData.active ? "On" : "Off"); color: shellRoot.themeTextPrimary; font.family: shellRoot.uiFont; font.pixelSize: 12 }
                                                MouseArea {
                                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        if (modelData.key === "nat") shellRoot.naturalScroll = !shellRoot.naturalScroll;
                                                        else shellRoot.tapToClick = !shellRoot.tapToClick;
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }

                                // 3. KEYBOARD
                                Column {
                                    visible: settingsWin.activePage === "keyboard"
                                    width: parent.width
                                    spacing: 14
                                    Text { text: "Keyboard Layout"; color: shellRoot.themeTextPrimary; font.family: shellRoot.uiFont; font.pixelSize: 17; font.weight: Font.Bold }
                                    Row {
                                        spacing: 8
                                        Repeater {
                                            model: ["us", "gb", "de", "fr", "in"]
                                            delegate: Rectangle {
                                                required property string modelData
                                                readonly property bool active: shellRoot.kbLayout === modelData
                                                width: 64; height: 34; radius: 10
                                                color: active ? shellRoot.themeAccentSoft : shellRoot.themePillBg
                                                border.width: 1; border.color: active ? shellRoot.themeAccent : shellRoot.themeRim
                                                Text { anchors.centerIn: parent; text: modelData.toUpperCase(); color: shellRoot.themeTextPrimary; font.family: shellRoot.uiFont; font.pixelSize: 12; font.weight: Font.SemiBold }
                                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: shellRoot.kbLayout = modelData }
                                            }
                                        }
                                    }
                                }

                                // 4. SOUND
                                Column {
                                    visible: settingsWin.activePage === "sound"
                                    width: parent.width
                                    spacing: 14
                                    Text { text: "Sound & Output Volume"; color: shellRoot.themeTextPrimary; font.family: shellRoot.uiFont; font.pixelSize: 17; font.weight: Font.Bold }
                                    Text {
                                        text: "Current Output Volume: " + Math.round((shellRoot.audioSink?.audio?.volume ?? 0.5) * 100) + "%"
                                        color: shellRoot.themeTextMuted; font.family: shellRoot.uiFont; font.pixelSize: 12
                                    }
                                    Row {
                                        spacing: 8
                                        Repeater {
                                            model: [
                                                { label: "Mute", cmd: "wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle" },
                                                { label: "- 10%", cmd: "wpctl set-volume @DEFAULT_AUDIO_SINK@ 10%-" },
                                                { label: "+ 10%", cmd: "wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ 10%+" }
                                            ]
                                            delegate: Rectangle {
                                                required property var modelData
                                                width: 90; height: 34; radius: 10
                                                color: shellRoot.themePillBg; border.width: 1; border.color: shellRoot.themeRim
                                                Text { anchors.centerIn: parent; text: modelData.label; color: shellRoot.themeTextPrimary; font.family: shellRoot.uiFont; font.pixelSize: 12 }
                                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Quickshell.execDetached(["sh", "-c", modelData.cmd]) }
                                            }
                                        }
                                    }
                                }

                                // 5. DISPLAY & BRIGHTNESS
                                Column {
                                    visible: settingsWin.activePage === "display"
                                    width: parent.width
                                    spacing: 14
                                    Text { text: "Display & Brightness"; color: shellRoot.themeTextPrimary; font.family: shellRoot.uiFont; font.pixelSize: 17; font.weight: Font.Bold }
                                    Text {
                                        text: "Display: " + (targetScreen ? (targetScreen.width + " × " + targetScreen.height) : "Primary") + "  ·  Brightness: " + shellRoot.brightnessPct + "%"
                                        color: shellRoot.themeTextMuted; font.family: shellRoot.uiFont; font.pixelSize: 12
                                    }
                                    Row {
                                        spacing: 8
                                        Repeater {
                                            model: [25, 50, 75, 100]
                                            delegate: Rectangle {
                                                required property int modelData
                                                width: 68; height: 34; radius: 10
                                                color: Math.abs(shellRoot.brightnessPct - modelData) < 10 ? shellRoot.themeAccentSoft : shellRoot.themePillBg
                                                border.width: 1; border.color: shellRoot.themeRim
                                                Text { anchors.centerIn: parent; text: modelData + "%"; color: shellRoot.themeTextPrimary; font.family: shellRoot.uiFont; font.pixelSize: 12 }
                                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Quickshell.execDetached(["brightnessctl", "set", modelData + "%"]) }
                                            }
                                        }
                                    }
                                }

                                // 6. BLUETOOTH
                                Column {
                                    visible: settingsWin.activePage === "bluetooth"
                                    width: parent.width
                                    spacing: 14
                                    Text { text: "Bluetooth"; color: shellRoot.themeTextPrimary; font.family: shellRoot.uiFont; font.pixelSize: 17; font.weight: Font.Bold }
                                    Rectangle {
                                        width: 180; height: 36; radius: 11
                                        color: shellRoot.btPowered ? shellRoot.themeAccentSoft : shellRoot.themePillBg
                                        border.width: 1; border.color: shellRoot.btPowered ? shellRoot.themeAccent : shellRoot.themeRim
                                        Text { anchors.centerIn: parent; text: "Bluetooth: " + (shellRoot.btPowered ? "On" : "Off"); color: shellRoot.themeTextPrimary; font.family: shellRoot.uiFont; font.pixelSize: 12; font.weight: Font.SemiBold }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Quickshell.execDetached(["bluetoothctl", "power", shellRoot.btPowered ? "off" : "on"]) }
                                    }
                                }

                                // 7. WI-FI & INTERNET
                                Column {
                                    visible: settingsWin.activePage === "wifi"
                                    width: parent.width
                                    spacing: 14
                                    Text { text: "Wi-Fi & Internet"; color: shellRoot.themeTextPrimary; font.family: shellRoot.uiFont; font.pixelSize: 17; font.weight: Font.Bold }
                                    Row {
                                        spacing: 10
                                        Rectangle {
                                            width: 160; height: 36; radius: 11
                                            color: shellRoot.wifiEnabled ? shellRoot.themeAccentSoft : shellRoot.themePillBg
                                            border.width: 1; border.color: shellRoot.wifiEnabled ? shellRoot.themeAccent : shellRoot.themeRim
                                            Text { anchors.centerIn: parent; text: "Wi-Fi: " + (shellRoot.wifiEnabled ? "Enabled" : "Disabled"); color: shellRoot.themeTextPrimary; font.family: shellRoot.uiFont; font.pixelSize: 12; font.weight: Font.SemiBold }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Quickshell.execDetached(["nmcli", "radio", "wifi", shellRoot.wifiEnabled ? "off" : "on"]) }
                                        }
                                        Rectangle {
                                            width: 110; height: 36; radius: 11
                                            color: shellRoot.themePillBg; border.width: 1; border.color: shellRoot.themeRim
                                            Text { anchors.centerIn: parent; text: "Scan Networks"; color: shellRoot.themeTextPrimary; font.family: shellRoot.uiFont; font.pixelSize: 12 }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: shellRoot.scanWifi() }
                                        }
                                    }
                                    Repeater {
                                        model: shellRoot.wifiNetworks
                                        delegate: Rectangle {
                                            required property var modelData
                                            width: parent.width; height: 36; radius: 10
                                            color: modelData.active ? shellRoot.themeAccentSoft : shellRoot.themePillBg
                                            border.width: 1; border.color: shellRoot.themeRim
                                            Text {
                                                anchors.verticalCenter: parent.verticalCenter
                                                anchors.left: parent.left; anchors.leftMargin: 12
                                                text: modelData.ssid + (modelData.active ? " (Connected)" : "")
                                                color: shellRoot.themeTextPrimary; font.family: shellRoot.uiFont; font.pixelSize: 12
                                            }
                                        }
                                    }
                                }

                                // 8. WALLPAPER & LOCKSCREEN
                                Column {
                                    visible: settingsWin.activePage === "wallpaper"
                                    width: parent.width
                                    spacing: 14
                                    RowLayout {
                                        width: parent.width
                                        Text { Layout.fillWidth: true; text: "Wallpaper & Lockscreen"; color: shellRoot.themeTextPrimary; font.family: shellRoot.uiFont; font.pixelSize: 17; font.weight: Font.Bold }
                                        Rectangle {
                                            height: 30; width: 132; radius: 15
                                            color: shellRoot.themeAccentSoft; border.width: 1; border.color: shellRoot.themeAccent
                                            Text { anchors.centerIn: parent; text: "+ Add Wallpaper"; color: shellRoot.themeTextPrimary; font.family: shellRoot.uiFont; font.pixelSize: 11; font.weight: Font.SemiBold }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: if (!addWallpaperProc.running) addWallpaperProc.running = true }
                                        }
                                    }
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
                                                height: 32; width: 156; radius: 16
                                                color: active ? shellRoot.themeAccentSoft : shellRoot.themePillBg
                                                border.width: 1; border.color: active ? shellRoot.themeAccent : shellRoot.themeRim
                                                Text { anchors.centerIn: parent; text: modelData.label; color: shellRoot.themeTextPrimary; font.family: shellRoot.uiFont; font.pixelSize: 12; font.weight: Font.SemiBold }
                                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: shellRoot.wallpaperTarget = modelData.id }
                                            }
                                        }
                                    }
                                    Grid {
                                        width: parent.width
                                        columns: 3
                                        columnSpacing: 12
                                        rowSpacing: 12
                                        Rectangle {
                                            readonly property bool isLock: shellRoot.wallpaperTarget === "lockscreen"
                                            readonly property bool active: isLock ? (shellRoot.activeLockWallpaper === "unsplash") : !shellRoot.hasCustomWallpaper
                                            width: (pageCol.width - 24) / 3; height: 96; radius: 14
                                            color: active ? shellRoot.themeAccentSoft : shellRoot.themePillBg
                                            border.width: active ? 2 : 1; border.color: active ? shellRoot.themeAccent : shellRoot.themeRim
                                            Text { anchors.centerIn: parent; text: parent.isLock ? "Unsplash Default" : "Theme Auto"; color: shellRoot.themeTextPrimary; font.family: shellRoot.uiFont; font.pixelSize: 12; font.weight: Font.SemiBold }
                                            MouseArea {
                                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                onClicked: shellRoot.wallpaperTarget === "lockscreen" ? shellRoot.setLockWallpaper("unsplash") : shellRoot.resetDesktopWallpaper()
                                            }
                                        }
                                        Repeater {
                                            model: shellRoot.wallpapers
                                            delegate: Rectangle {
                                                required property var modelData
                                                readonly property bool active: shellRoot.wallpaperTarget === "lockscreen"
                                                    ? (modelData.path === shellRoot.activeLockWallpaper)
                                                    : (shellRoot.hasCustomWallpaper && modelData.path === shellRoot.activeWallpaper)
                                                width: (pageCol.width - 24) / 3; height: 96; radius: 14; color: shellRoot.themePillBg; clip: true
                                                Image { anchors.fill: parent; anchors.margins: 3; source: "file://" + modelData.path; fillMode: Image.PreserveAspectCrop; asynchronous: true }
                                                Rectangle { anchors.fill: parent; radius: 14; color: "transparent"; border.width: active ? 2.5 : 1; border.color: active ? shellRoot.themeAccent : shellRoot.themeRim }
                                                MouseArea {
                                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                    onClicked: shellRoot.wallpaperTarget === "lockscreen" ? shellRoot.setLockWallpaper(modelData.path) : shellRoot.setWallpaper(modelData.path)
                                                }
                                            }
                                        }
                                    }
                                }

                                // 9. COLORS & THEMES
                                Column {
                                    visible: settingsWin.activePage === "colors"
                                    width: parent.width
                                    spacing: 14
                                    Text { text: "Colors & Themes"; color: shellRoot.themeTextPrimary; font.family: shellRoot.uiFont; font.pixelSize: 17; font.weight: Font.Bold }
                                    Row {
                                        spacing: 10
                                        Rectangle {
                                            width: 120; height: 36; radius: 11
                                            color: !shellRoot.isDarkTheme ? shellRoot.themeAccentSoft : shellRoot.themePillBg
                                            border.width: 1; border.color: !shellRoot.isDarkTheme ? shellRoot.themeAccent : shellRoot.themeRim
                                            Text { anchors.centerIn: parent; text: "Light Mode"; color: shellRoot.themeTextPrimary; font.family: shellRoot.uiFont; font.pixelSize: 12; font.weight: Font.SemiBold }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: shellRoot.setLightDarkMode(false) }
                                        }
                                        Rectangle {
                                            width: 120; height: 36; radius: 11
                                            color: shellRoot.isDarkTheme ? shellRoot.themeAccentSoft : shellRoot.themePillBg
                                            border.width: 1; border.color: shellRoot.isDarkTheme ? shellRoot.themeAccent : shellRoot.themeRim
                                            Text { anchors.centerIn: parent; text: "Dark Mode"; color: shellRoot.themeTextPrimary; font.family: shellRoot.uiFont; font.pixelSize: 12; font.weight: Font.SemiBold }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: shellRoot.setLightDarkMode(true) }
                                        }
                                    }
                                    Row {
                                        spacing: 12
                                        Repeater {
                                            model: [
                                                { hue: 38, hex: "#F59E0B" }, { hue: 198, hex: "#38BDF8" }, { hue: 270, hex: "#A855F7" },
                                                { hue: 330, hex: "#EC4899" }, { hue: 156, hex: "#34D399" }, { hue: 0, hex: "#F87171" }
                                            ]
                                            delegate: Rectangle {
                                                required property var modelData
                                                width: 30; height: 30; radius: 15; color: modelData.hex
                                                border.width: !shellRoot.dynamicTheme && Math.abs(shellRoot.customHue - modelData.hue) < 8 ? 3 : 1
                                                border.color: "#FFFFFF"
                                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: shellRoot.setCustomAccentHue(modelData.hue) }
                                            }
                                        }
                                    }
                                }

                                // 10. DOCK
                                Column {
                                    visible: settingsWin.activePage === "dock"
                                    width: parent.width
                                    spacing: 14
                                    Text { text: "Dock Customization"; color: shellRoot.themeTextPrimary; font.family: shellRoot.uiFont; font.pixelSize: 17; font.weight: Font.Bold }
                                    Grid {
                                        width: parent.width; columns: 2; columnSpacing: 10; rowSpacing: 10
                                        Repeater {
                                            model: [
                                                { id: "always", label: "Always visible" }, { id: "autohide", label: "Auto hide" },
                                                { id: "dodge", label: "Dodge windows" }, { id: "below", label: "Windows go below" }
                                            ]
                                            delegate: Rectangle {
                                                required property var modelData
                                                readonly property bool active: shellRoot.dockVisibility === modelData.id
                                                width: (pageCol.width - 10) / 2; height: 36; radius: 11
                                                color: active ? shellRoot.themeAccentSoft : shellRoot.themePillBg
                                                border.width: 1; border.color: active ? shellRoot.themeAccent : shellRoot.themeRim
                                                Text { anchors.centerIn: parent; text: modelData.label; color: shellRoot.themeTextPrimary; font.family: shellRoot.uiFont; font.pixelSize: 12 }
                                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: shellRoot.dockVisibility = modelData.id }
                                            }
                                        }
                                    }
                                    Grid {
                                        width: parent.width; columns: 3; columnSpacing: 10; rowSpacing: 10
                                        Repeater {
                                            model: [
                                                { title: "Alignment", val: shellRoot.dockAlign, key: "align" },
                                                { title: "Width", val: shellRoot.dockWidthMode, key: "width" },
                                                { title: "Style", val: shellRoot.dockFloating ? "Floating" : "Merged", key: "float" },
                                                { title: "Opacity", val: shellRoot.dockTranslucent ? "Translucent" : "Solid", key: "opacity" },
                                                { title: "Magnify", val: shellRoot.dockMagnify ? "Dynamic" : "Standard", key: "magnify" }
                                            ]
                                            delegate: Rectangle {
                                                required property var modelData
                                                width: (pageCol.width - 20) / 3; height: 50; radius: 11
                                                color: shellRoot.themePillBg; border.width: 1; border.color: shellRoot.themeRim
                                                Text { anchors.centerIn: parent; text: modelData.title + ": " + modelData.val; color: shellRoot.themeTextPrimary; font.family: shellRoot.uiFont; font.pixelSize: 11 }
                                                MouseArea {
                                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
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
                                }

                                // 11. ANIMATIONS
                                Column {
                                    visible: settingsWin.activePage === "animations"
                                    width: parent.width
                                    spacing: 14
                                    Text { text: "Animations & Desktop"; color: shellRoot.themeTextPrimary; font.family: shellRoot.uiFont; font.pixelSize: 17; font.weight: Font.Bold }
                                    Row {
                                        spacing: 8
                                        Repeater {
                                            model: [
                                                { label: "Instant (0x)", val: 0.0 }, { label: "Fast (0.6x)", val: 0.6 },
                                                { label: "Normal (1.0x)", val: 1.0 }, { label: "Relaxed (1.5x)", val: 1.5 }
                                            ]
                                            delegate: Rectangle {
                                                required property var modelData
                                                readonly property bool active: Math.abs(shellRoot.animScale - modelData.val) < 0.05
                                                width: 110; height: 36; radius: 11
                                                color: active ? shellRoot.themeAccentSoft : shellRoot.themePillBg
                                                border.width: 1; border.color: active ? shellRoot.themeAccent : shellRoot.themeRim
                                                Text { anchors.centerIn: parent; text: modelData.label; color: shellRoot.themeTextPrimary; font.family: shellRoot.uiFont; font.pixelSize: 11 }
                                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: shellRoot.animScale = modelData.val }
                                            }
                                        }
                                    }
                                }

                                // 12. WINDOW MANAGEMENT
                                Column {
                                    visible: settingsWin.activePage === "windows"
                                    width: parent.width
                                    spacing: 14
                                    Text { text: "Window Management"; color: shellRoot.themeTextPrimary; font.family: shellRoot.uiFont; font.pixelSize: 17; font.weight: Font.Bold }
                                    Rectangle {
                                        width: 190; height: 38; radius: 11
                                        color: shellRoot.wobblyWindows ? shellRoot.themeAccentSoft : shellRoot.themePillBg
                                        border.width: 1; border.color: shellRoot.wobblyWindows ? shellRoot.themeAccent : shellRoot.themeRim
                                        Text { anchors.centerIn: parent; text: "Wobbly Windows: " + (shellRoot.wobblyWindows ? "On" : "Off"); color: shellRoot.themeTextPrimary; font.family: shellRoot.uiFont; font.pixelSize: 12 }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: shellRoot.wobblyWindows = !shellRoot.wobblyWindows }
                                    }
                                }

                                // 13. SCREEN LOCKING
                                Column {
                                    visible: settingsWin.activePage === "locking"
                                    width: parent.width
                                    spacing: 14
                                    Text { text: "Screen Locking"; color: shellRoot.themeTextPrimary; font.family: shellRoot.uiFont; font.pixelSize: 17; font.weight: Font.Bold }
                                    Row {
                                        spacing: 10
                                        Rectangle {
                                            width: 130; height: 36; radius: 11
                                            color: shellRoot.themeAccentSoft; border.width: 1; border.color: shellRoot.themeAccent
                                            Text { anchors.centerIn: parent; text: "Lock Screen Now"; color: shellRoot.themeTextPrimary; font.family: shellRoot.uiFont; font.pixelSize: 12; font.weight: Font.SemiBold }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: shellRoot.triggerLock() }
                                        }
                                        Rectangle {
                                            width: 170; height: 36; radius: 11
                                            color: shellRoot.themePillBg; border.width: 1; border.color: shellRoot.themeRim
                                            Text { anchors.centerIn: parent; text: "Use Unsplash Default"; color: shellRoot.themeTextPrimary; font.family: shellRoot.uiFont; font.pixelSize: 12 }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: shellRoot.setLockWallpaper("unsplash") }
                                        }
                                    }
                                }

                                // 14. DATE & TIME
                                Column {
                                    visible: settingsWin.activePage === "datetime"
                                    width: parent.width
                                    spacing: 14
                                    Text { text: "Date & Time"; color: shellRoot.themeTextPrimary; font.family: shellRoot.uiFont; font.pixelSize: 17; font.weight: Font.Bold }
                                    Row {
                                        spacing: 10
                                        Repeater {
                                            model: [
                                                { label: "12-Hour (AM/PM)", v24: false },
                                                { label: "24-Hour Clock", v24: true }
                                            ]
                                            delegate: Rectangle {
                                                required property var modelData
                                                readonly property bool active: shellRoot.use24HourClock === modelData.v24
                                                width: 140; height: 36; radius: 11
                                                color: active ? shellRoot.themeAccentSoft : shellRoot.themePillBg
                                                border.width: 1; border.color: active ? shellRoot.themeAccent : shellRoot.themeRim
                                                Text { anchors.centerIn: parent; text: modelData.label; color: shellRoot.themeTextPrimary; font.family: shellRoot.uiFont; font.pixelSize: 12 }
                                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: shellRoot.use24HourClock = modelData.v24 }
                                            }
                                        }
                                    }
                                }

                                // 15. ABOUT THIS SYSTEM
                                Column {
                                    visible: settingsWin.activePage === "about"
                                    width: parent.width
                                    spacing: 10
                                    Text { text: "About this System"; color: shellRoot.themeTextPrimary; font.family: shellRoot.uiFont; font.pixelSize: 17; font.weight: Font.Bold }
                                    Text { text: "OS: Arcade Linux (Arcade Candy Desktop)"; color: shellRoot.themeTextPrimary; font.family: shellRoot.uiFont; font.pixelSize: 13 }
                                    Text { text: "Kernel: " + (shellRoot.systemKernel || "Linux"); color: shellRoot.themeTextMuted; font.family: shellRoot.uiFont; font.pixelSize: 12 }
                                    Text { text: "Processor: " + (shellRoot.systemCpuModel || "x86_64"); color: shellRoot.themeTextMuted; font.family: shellRoot.uiFont; font.pixelSize: 12 }
                                    Text { text: "CPU Load: " + shellRoot.cpuText + "  ·  Memory: " + shellRoot.ramText; color: shellRoot.themeTextMuted; font.family: shellRoot.uiFont; font.pixelSize: 12 }
                                }

                                // 16. USERS
                                Column {
                                    visible: settingsWin.activePage === "users"
                                    width: parent.width
                                    spacing: 12
                                    Text { text: "Users"; color: shellRoot.themeTextPrimary; font.family: shellRoot.uiFont; font.pixelSize: 17; font.weight: Font.Bold }
                                    Text { text: "Current Session User: " + shellRoot.currentUser; color: shellRoot.themeTextPrimary; font.family: shellRoot.uiFont; font.pixelSize: 13 }
                                }

                                // 17. POWER MANAGEMENT
                                Column {
                                    visible: settingsWin.activePage === "power"
                                    width: parent.width
                                    spacing: 14
                                    Text { text: "Power Management"; color: shellRoot.themeTextPrimary; font.family: shellRoot.uiFont; font.pixelSize: 17; font.weight: Font.Bold }
                                    Row {
                                        spacing: 10
                                        Repeater {
                                            model: [
                                                { label: "Lock Screen", action: "lock" },
                                                { label: "Change Session", action: "session" },
                                                { label: "Restart", action: "reboot" },
                                                { label: "Shut Down", action: "poweroff" }
                                            ]
                                            delegate: Rectangle {
                                                required property var modelData
                                                width: 120; height: 36; radius: 11
                                                color: shellRoot.themePillBg; border.width: 1; border.color: shellRoot.themeRim
                                                Text { anchors.centerIn: parent; text: modelData.label; color: shellRoot.themeTextPrimary; font.family: shellRoot.uiFont; font.pixelSize: 12 }
                                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: shellRoot.executeLauncherItem({ isCommand: true, action: modelData.action }) }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // BOTTOM BAR (Reset / Done)
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 1
                            color: shellRoot.themeRim
                        }
                        Item {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 46

                            Rectangle {
                                anchors.left: parent.left
                                anchors.leftMargin: 16
                                anchors.verticalCenter: parent.verticalCenter
                                width: 84; height: 30; radius: 10
                                color: shellRoot.themePillBg; border.width: 1; border.color: shellRoot.themeRim
                                Text { anchors.centerIn: parent; text: "Reset"; color: shellRoot.themeTextMuted; font.family: shellRoot.uiFont; font.pixelSize: 12 }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        shellRoot.setLightDarkMode(false);
                                        shellRoot.resetDesktopWallpaper();
                                        shellRoot.dockAlign = "center";
                                        shellRoot.dockWidthMode = "fit";
                                        shellRoot.dockVisibility = "dodge";
                                        shellRoot.dockTranslucent = true;
                                        shellRoot.dockFloating = false;
                                        shellRoot.dockMagnify = true;
                                        shellRoot.dockIconSize = 48;
                                        shellRoot.animScale = 1.0;
                                    }
                                }
                            }

                            Rectangle {
                                anchors.right: parent.right
                                anchors.rightMargin: 16
                                anchors.verticalCenter: parent.verticalCenter
                                width: 84; height: 30; radius: 10
                                color: shellRoot.themeAccentSoft; border.width: 1; border.color: shellRoot.themeAccent
                                Text { anchors.centerIn: parent; text: "Done"; color: shellRoot.themeTextPrimary; font.family: shellRoot.uiFont; font.pixelSize: 12; font.weight: Font.SemiBold }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: shellRoot.settingsOpen = false }
                            }
                        }
                    }
                }
            }
        }
    }
}
