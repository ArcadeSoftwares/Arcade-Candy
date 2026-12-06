import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire

ShellRoot {
    id: app

    readonly property string uiFont: {
        const installed = Qt.fontFamilies();
        for (const f of ["Inter", "Cantarell", "Noto Sans", "SF Pro Text", "SF Pro Display"]) {
            if (installed.indexOf(f) >= 0)
                return f;
        }
        return "sans-serif";
    }

    // Live state synced from desktop shell via IPC
    property bool isDarkTheme: false
    property bool dynamicTheme: true
    property real customHue: 38
    property color themeSurfaceSolid: isDarkTheme ? "#1D1E24" : "#F5F5F7"
    property color themeAccent: "#0A84FF"
    property string activeWallpaper: ""
    property bool hasCustomWallpaper: false
    property string activeLockWallpaper: "unsplash"
    property string wallpaperTarget: "desktop"
    property var wallpapers: []

    property string dockAlign: "center"
    property string dockWidthMode: "fit"
    property string dockVisibility: "dodge"
    property bool dockTranslucent: true
    property bool dockFloating: false
    property bool dockMagnify: true
    property int dockIconSize: 48

    property real animScale: 1.0
    property bool use24HourClock: false
    property string desktopIconSizeMode: "medium"
    property string desktopSortMode: "name"
    property bool naturalScroll: true
    property bool tapToClick: true
    property string kbLayout: "us"
    property bool wobblyWindows: true

    property string currentUser: Quickshell.env("USER") || "arcade"
    property string userAvatarPath: ""
    property string cpuText: "0%"
    property string ramText: "0%"
    property int brightnessPct: 100
    property bool wifiEnabled: true
    property bool wifiUp: false
    property bool btPowered: false
    property var wifiNetworks: []
    property string systemKernel: "Linux"
    property string systemCpuModel: "x86_64"

    property string activePage: "appearance"
    property string searchQuery: ""
    property bool searchOpen: false

    readonly property color sidebarBg: isDarkTheme ? "#2E2E32" : "#EBEBEB"
    readonly property color contentBg: isDarkTheme ? "#222226" : "#FAFAFA"
    readonly property color cardBg: isDarkTheme ? "#2E2E32" : "#FFFFFF"
    readonly property color pillBg: isDarkTheme ? "#38383C" : "#E6E6EA"
    readonly property color pillHover: isDarkTheme ? "#45454A" : "#DCDCE2"
    readonly property color sidebarHover: isDarkTheme ? "#14FFFFFF" : "#0D000000"
    readonly property color sidebarActive: isDarkTheme ? "#1FFFFFFF" : "#18000000"
    readonly property color dividerColor: isDarkTheme ? "#18181B" : "#D5D5DA"
    readonly property color rimColor: isDarkTheme ? "#14FFFFFF" : "#14000000"
    readonly property color textPrimary: isDarkTheme ? "#F2F2F4" : "#1E1E22"
    readonly property color textMuted: isDarkTheme ? "#9A9996" : "#68676B"
    readonly property color accentSoft: Qt.rgba(themeAccent.r, themeAccent.g, themeAccent.b, 0.18)

    readonly property PwNode audioSink: Pipewire.defaultAudioSink
    PwObjectTracker { objects: [app.audioSink] }

    readonly property var pages: [
        { id: "wifi", section: "Connectivity", label: "Wi-Fi", badge: "#007AFF", svg: "M5 12.55 A11 11 0 0 1 19 12.55 M8.53 16.11 A6 6 0 0 1 15.47 16.11 M12 20 L12.01 20" },
        { id: "bluetooth", section: "Connectivity", label: "Bluetooth", badge: "#0A84FF", svg: "M6.5 6.5 L17.5 17.5 L12 22 L12 2 L17.5 6.5 L6.5 17.5" },
        { id: "appearance", section: "Personalization", label: "Appearance", badge: "#AF52DE", svg: "M12 2 A10 10 0 0 0 12 22 A2 2 0 0 0 14 20 L14 19 A2 2 0 0 1 16 17 L18 17 A4 4 0 0 0 22 13 A10 10 0 0 0 12 2 Z" },
        { id: "wallpaper", section: "Personalization", label: "Wallpaper", badge: "#30B0C7", svg: "M4 5 L20 5 L20 19 L4 19 Z M8.5 10 A1.5 1.5 0 1 0 8.5 10.01 M20 15 L15 10 L5 19" },
        { id: "dock", section: "Personalization", label: "Desktop & Dock", badge: "#5856D6", svg: "M4 5 L20 5 L20 19 L4 19 Z M4 15 L20 15" },
        { id: "sound", section: "Hardware", label: "Sound", badge: "#FF2D55", svg: "M11 5 L6 9 L2 9 L2 15 L6 15 L11 19 Z M15.5 8.5 A5 5 0 0 1 15.5 15.5" },
        { id: "displays", section: "Hardware", label: "Displays", badge: "#007AFF", svg: "M2 4 L22 4 L22 17 L2 17 Z M8 21 L16 21 M12 17 L12 21" },
        { id: "input", section: "Hardware", label: "Keyboard & Mouse", badge: "#8E8E93", svg: "M12 2 A6 6 0 0 0 6 8 L6 16 A6 6 0 0 0 18 16 L18 8 A6 6 0 0 0 12 2 Z M12 6 L12 10" },
        { id: "lockscreen", section: "System", label: "Lock Screen", badge: "#34C759", svg: "M6 11 L18 11 L18 20 L6 20 Z M8 11 L8 7 A4 4 0 0 1 16 7 L16 11" },
        { id: "datetime", section: "System", label: "Date & Time", badge: "#FF9500", svg: "M12 2 A10 10 0 1 0 12 22 A10 10 0 1 0 12 2 Z M12 6 L12 12 L16 14" },
        { id: "about", section: "System", label: "General & About", badge: "#636366", svg: "M12 2 A10 10 0 1 0 12 22 A10 10 0 1 0 12 2 Z M12 16 L12 12 M12 8 L12.01 8" },
        { id: "power", section: "System", label: "Session & Power", badge: "#FF3B30", svg: "M18.36 6.64 A9 9 0 1 1 5.64 6.64 M12 2 L12 12" }
    ]

    readonly property var filteredPages: {
        const q = app.searchQuery.trim().toLowerCase();
        if (!q) return app.pages;
        return app.pages.filter(p => p.label.toLowerCase().indexOf(q) !== -1 || p.section.toLowerCase().indexOf(q) !== -1);
    }

    readonly property string activePageTitle: {
        for (let i = 0; i < app.pages.length; i++) {
            if (app.pages[i].id === app.activePage) return app.pages[i].label;
        }
        return "System Settings";
    }

    // Inline SVG Icon helper
    component SvgIcon: Item {
        id: ic
        required property string svgPath
        property real iconSize: 16
        property color strokeColor: app.textPrimary
        property real strokeWidth: 1.9
        width: iconSize; height: iconSize
        Shape {
            width: 24; height: 24
            scale: ic.iconSize / 24.0
            transformOrigin: Item.TopLeft
            antialiasing: true
            ShapePath {
                strokeColor: ic.strokeColor
                fillColor: "transparent"
                strokeWidth: ic.strokeWidth
                capStyle: ShapePath.RoundCap
                joinStyle: ShapePath.RoundJoin
                PathSvg { path: ic.svgPath }
            }
        }
    }

    // Adwaita-style Toggle Switch
    component AppleSwitch: Rectangle {
        id: sw
        property bool checked: false
        signal toggled(bool nextVal)
        width: 44; height: 24; radius: 12
        color: checked ? app.themeAccent : app.pillBg
        Behavior on color { ColorAnimation { duration: 150 } }
        Rectangle {
            width: 18; height: 18; radius: 9
            anchors.verticalCenter: parent.verticalCenter
            x: sw.checked ? (parent.width - width - 3) : 3
            color: "#FFFFFF"
            Behavior on x { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: sw.toggled(!sw.checked)
        }
    }

    // Sync live state from desktop shell via IPC
    Process {
        id: stateSyncProc
        command: ["qs", "ipc", "-p", "/etc/arcade-candy/desktop/shell.qml", "call", "arcade-settings", "getState"]
        stdout: StdioCollector {
            onStreamFinished: {
                const raw = text.trim();
                if (!raw) return;
                try {
                    const s = JSON.parse(raw);
                    app.isDarkTheme = Boolean(s.isDarkTheme);
                    app.dynamicTheme = Boolean(s.dynamicTheme);
                    app.customHue = Number(s.customHue ?? 38);
                    if (s.themeAccent) app.themeAccent = s.themeAccent;
                    if (s.themeSurfaceSolid) app.themeSurfaceSolid = s.themeSurfaceSolid;
                    app.activeWallpaper = s.activeWallpaper || "";
                    app.hasCustomWallpaper = Boolean(s.hasCustomWallpaper);
                    app.activeLockWallpaper = s.activeLockWallpaper || "unsplash";
                    app.wallpaperTarget = s.wallpaperTarget || "desktop";
                    app.wallpapers = s.wallpapers || [];
                    app.dockAlign = s.dockAlign || "center";
                    app.dockWidthMode = s.dockWidthMode || "fit";
                    app.dockVisibility = s.dockVisibility || "dodge";
                    app.dockTranslucent = Boolean(s.dockTranslucent);
                    app.dockFloating = Boolean(s.dockFloating);
                    app.dockMagnify = Boolean(s.dockMagnify);
                    app.dockIconSize = Number(s.dockIconSize ?? 48);
                    app.animScale = Number(s.animScale ?? 1.0);
                    app.use24HourClock = Boolean(s.use24HourClock);
                    app.desktopIconSizeMode = s.desktopIconSizeMode || "medium";
                    app.desktopSortMode = s.desktopSortMode || "name";
                    app.naturalScroll = Boolean(s.naturalScroll);
                    app.tapToClick = Boolean(s.tapToClick);
                    app.kbLayout = s.kbLayout || "us";
                    app.wobblyWindows = Boolean(s.wobblyWindows);
                    app.currentUser = s.currentUser || app.currentUser;
                    app.userAvatarPath = s.userAvatarPath || "";
                    app.cpuText = s.cpuText || "0%";
                    app.ramText = s.ramText || "0%";
                    app.brightnessPct = Number(s.brightnessPct ?? 100);
                    app.wifiEnabled = Boolean(s.wifiEnabled);
                    app.wifiUp = Boolean(s.wifiUp);
                    app.btPowered = Boolean(s.btPowered);
                    app.wifiNetworks = s.wifiNetworks || [];
                    app.systemKernel = s.systemKernel || "Linux";
                    app.systemCpuModel = s.systemCpuModel || "x86_64";
                } catch (e) {}
            }
        }
        Component.onCompleted: running = true
    }

    Timer {
        interval: 1500
        repeat: true
        running: true
        onTriggered: if (!stateSyncProc.running) stateSyncProc.running = true
    }

    function pushTheme(dark, dynamic, hue) {
        app.isDarkTheme = dark;
        app.dynamicTheme = dynamic;
        app.customHue = hue;
        Quickshell.execDetached(["qs", "ipc", "-p", "/etc/arcade-candy/desktop/shell.qml", "call", "arcade-settings", "setTheme", String(dark), String(dynamic), String(hue)]);
    }

    function pushWallpaper(target, path) {
        app.wallpaperTarget = target;
        if (target === "lockscreen") app.activeLockWallpaper = path;
        else { app.hasCustomWallpaper = (path !== "auto"); if (path !== "auto") app.activeWallpaper = path; }
        Quickshell.execDetached(["qs", "ipc", "-p", "/etc/arcade-candy/desktop/shell.qml", "call", "arcade-settings", "setWallpaperTarget", target, path]);
    }

    function pushDock() {
        Quickshell.execDetached([
            "qs", "ipc", "-p", "/etc/arcade-candy/desktop/shell.qml", "call", "arcade-settings", "setDock",
            app.dockAlign, app.dockWidthMode, app.dockVisibility,
            String(app.dockTranslucent), String(app.dockFloating), String(app.dockMagnify), String(app.dockIconSize)
        ]);
    }

    function pushBehavior() {
        Quickshell.execDetached([
            "qs", "ipc", "-p", "/etc/arcade-candy/desktop/shell.qml", "call", "arcade-settings", "setBehavior",
            String(app.animScale), String(app.use24HourClock), app.desktopIconSizeMode, app.desktopSortMode,
            String(app.naturalScroll), String(app.tapToClick), app.kbLayout, String(app.wobblyWindows)
        ]);
    }

    function pushAction(name) {
        Quickshell.execDetached(["qs", "ipc", "-p", "/etc/arcade-candy/desktop/shell.qml", "call", "arcade-settings", "action", name]);
    }

    // REAL WAYLAND FLOATING WINDOW (supports wobbly, drag, resize, minimize, maximize, never closes on outside click)
    FloatingWindow {
        id: win
        title: "System Settings"
        color: "transparent"
        implicitWidth: 920
        implicitHeight: 620
        minimumSize: Qt.size(720, 480)
        visible: true

        Rectangle {
            anchors.fill: parent
            radius: win.maximized ? 0 : 14
            color: app.contentBg
            border.width: win.maximized ? 0 : 1
            border.color: app.rimColor
            clip: true

            RowLayout {
                anchors.fill: parent
                spacing: 0

                // GNOME / ADWAITA-STYLE LEFT SIDEBAR
                Rectangle {
                    Layout.preferredWidth: 228
                    Layout.fillHeight: true
                    color: app.sidebarBg

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        anchors.topMargin: 0
                        anchors.bottomMargin: 8
                        spacing: 6

                        // Sidebar Headerbar (Search toggle + centered "Settings" title + Drag)
                        Item {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 46

                            MouseArea {
                                anchors.fill: parent
                                onPressed: win.startSystemMove()
                                onDoubleClicked: win.maximized = !win.maximized
                            }

                            Rectangle {
                                anchors.left: parent.left
                                anchors.leftMargin: 2
                                anchors.verticalCenter: parent.verticalCenter
                                width: 32; height: 32; radius: 6
                                color: (app.searchOpen || app.searchQuery.length > 0) ? app.sidebarActive : (searchBtnMa.containsMouse ? app.sidebarHover : "transparent")

                                SvgIcon {
                                    anchors.centerIn: parent
                                    iconSize: 15
                                    strokeColor: app.textPrimary
                                    svgPath: "M11 3 A8 8 0 1 0 11 19 A8 8 0 1 0 11 3 M21 21 L16.65 16.65"
                                }

                                MouseArea {
                                    id: searchBtnMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        app.searchOpen = !app.searchOpen;
                                        if (app.searchOpen) {
                                            searchInput.forceActiveFocus();
                                        } else {
                                            app.searchQuery = "";
                                            searchInput.focus = false;
                                        }
                                    }
                                }
                            }

                            Text {
                                anchors.centerIn: parent
                                text: "Settings"
                                color: app.textPrimary
                                font.family: app.uiFont
                                font.pixelSize: 13.5
                                font.weight: Font.Bold
                            }
                        }

                        // Collapsible Adwaita Search Entry
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.leftMargin: 2
                            Layout.rightMargin: 2
                            visible: app.searchOpen || app.searchQuery.length > 0
                            height: 32
                            radius: 6
                            color: app.isDarkTheme ? "#1E1E22" : "#FFFFFF"
                            border.width: 1
                            border.color: searchInput.activeFocus ? app.themeAccent : app.rimColor

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 9
                                anchors.rightMargin: 8
                                spacing: 7

                                SvgIcon {
                                    Layout.alignment: Qt.AlignVCenter
                                    iconSize: 13
                                    strokeColor: app.textMuted
                                    svgPath: "M11 3 A8 8 0 1 0 11 19 A8 8 0 1 0 11 3 M21 21 L16.65 16.65"
                                }

                                TextInput {
                                    id: searchInput
                                    Layout.fillWidth: true
                                    Layout.alignment: Qt.AlignVCenter
                                    color: app.textPrimary
                                    font.family: app.uiFont
                                    font.pixelSize: 12.5
                                    text: app.searchQuery
                                    onTextChanged: app.searchQuery = text
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: "Search settings…"
                                        color: app.textMuted
                                        font.family: app.uiFont
                                        font.pixelSize: 12.5
                                        visible: parent.text.length === 0
                                    }
                                }

                                SvgIcon {
                                    Layout.alignment: Qt.AlignVCenter
                                    visible: app.searchQuery.length > 0
                                    iconSize: 12
                                    strokeColor: app.textMuted
                                    svgPath: "M18 6 L6 18 M6 6 L18 18"
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: app.searchQuery = ""
                                    }
                                }
                            }
                        }

                        // Compact User Profile Row (Adwaita sidebar style)
                        Rectangle {
                            Layout.fillWidth: true
                            height: 44
                            radius: 6
                            color: app.activePage === "about" ? app.sidebarActive : (profileMa.containsMouse ? app.sidebarHover : "transparent")

                            Row {
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.left: parent.left
                                anchors.leftMargin: 8
                                spacing: 10

                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 28; height: 28; radius: 14
                                    color: app.pillBg
                                    border.width: 1; border.color: app.rimColor

                                    Image {
                                        id: avatarImg
                                        anchors.fill: parent
                                        source: app.userAvatarPath ? ("file://" + app.userAvatarPath) : ""
                                        fillMode: Image.PreserveAspectCrop
                                        visible: false
                                    }
                                    Rectangle {
                                        id: avatarMask
                                        anchors.fill: avatarImg; radius: width / 2; visible: false; layer.enabled: true
                                    }
                                    MultiEffect {
                                        anchors.fill: avatarImg; source: avatarImg; maskEnabled: true; maskSource: avatarMask
                                        visible: app.userAvatarPath !== "" && avatarImg.status === Image.Ready
                                    }
                                    Text {
                                        anchors.centerIn: parent
                                        visible: app.userAvatarPath === "" || avatarImg.status !== Image.Ready
                                        text: (app.currentUser || "A").charAt(0).toUpperCase()
                                        color: app.textPrimary; font.family: app.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold
                                    }
                                }

                                Column {
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 1
                                    Text { text: app.currentUser; color: app.textPrimary; font.family: app.uiFont; font.pixelSize: 12.5; font.weight: Font.DemiBold }
                                    Text { text: "Arcade Candy OS"; color: app.textMuted; font.family: app.uiFont; font.pixelSize: 10.5 }
                                }
                            }

                            MouseArea {
                                id: profileMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: app.activePage = "about"
                            }
                        }

                        Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; Layout.leftMargin: 4; Layout.rightMargin: 4; color: app.rimColor }

                        // Sidebar List (GNOME Files style)
                        ListView {
                            id: sbList
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true
                            spacing: 2
                            model: app.filteredPages

                            delegate: Column {
                                required property var modelData
                                required property int index
                                readonly property bool showSec: index === 0 || app.filteredPages[index - 1].section !== modelData.section
                                readonly property bool active: app.activePage === modelData.id
                                width: sbList.width
                                spacing: 2

                                Item {
                                    visible: showSec && index > 0
                                    width: parent.width
                                    height: 11
                                    Rectangle {
                                        anchors.verticalCenter: parent.verticalCenter
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.leftMargin: 4
                                        anchors.rightMargin: 4
                                        height: 1
                                        color: app.rimColor
                                    }
                                }

                                Rectangle {
                                    width: parent.width
                                    height: 36
                                    radius: 6
                                    color: active ? app.sidebarActive : (sbM.containsMouse ? app.sidebarHover : "transparent")

                                    Row {
                                        anchors.verticalCenter: parent.verticalCenter
                                        anchors.left: parent.left
                                        anchors.leftMargin: 10
                                        spacing: 11

                                        SvgIcon {
                                            anchors.verticalCenter: parent.verticalCenter
                                            iconSize: 16
                                            strokeWidth: 1.75
                                            strokeColor: active ? app.textPrimary : app.textMuted
                                            svgPath: modelData.svg
                                        }

                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: modelData.label
                                            color: app.textPrimary
                                            font.family: app.uiFont
                                            font.pixelSize: 13
                                            font.weight: active ? Font.DemiBold : Font.Normal
                                        }
                                    }

                                    MouseArea {
                                        id: sbM
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: app.activePage = modelData.id
                                    }
                                }
                            }
                        }
                    }
                }

                // Vertical hairline divider (matches GNOME Files)
                Rectangle { Layout.preferredWidth: 1; Layout.fillHeight: true; color: app.dividerColor }

                // RIGHT CONTENT AREA (Seamless Adwaita Headerbar + Scrollable Cards)
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 0

                    // Right-side Headerbar (draggable, page title + GNOME window controls)
                    Item {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 46

                        MouseArea {
                            anchors.fill: parent
                            onPressed: win.startSystemMove()
                            onDoubleClicked: win.maximized = !win.maximized
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.leftMargin: 24
                            text: app.activePageTitle
                            color: app.textPrimary
                            font.family: app.uiFont
                            font.pixelSize: 15
                            font.weight: Font.Bold
                        }

                        // GNOME Adwaita Window Controls (Minimize, Maximize, Close)
                        Row {
                            anchors.right: parent.right
                            anchors.rightMargin: 12
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 8
                            z: 5

                            // Minimize
                            Rectangle {
                                width: 24; height: 24; radius: 12
                                color: minMa.containsMouse ? app.pillHover : app.pillBg
                                SvgIcon {
                                    anchors.centerIn: parent
                                    iconSize: 10
                                    strokeWidth: 1.8
                                    strokeColor: app.textPrimary
                                    svgPath: "M5 12 L19 12"
                                }
                                MouseArea {
                                    id: minMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: win.minimized = true
                                }
                            }

                            // Maximize / Restore
                            Rectangle {
                                width: 24; height: 24; radius: 12
                                color: maxMa.containsMouse ? app.pillHover : app.pillBg
                                SvgIcon {
                                    anchors.centerIn: parent
                                    iconSize: 10
                                    strokeWidth: 1.8
                                    strokeColor: app.textPrimary
                                    svgPath: "M5 5 L19 5 L19 19 L5 19 Z"
                                }
                                MouseArea {
                                    id: maxMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: win.maximized = !win.maximized
                                }
                            }

                            // Close
                            Rectangle {
                                width: 24; height: 24; radius: 12
                                color: closeMa.containsMouse ? app.pillHover : app.pillBg
                                SvgIcon {
                                    anchors.centerIn: parent
                                    iconSize: 10
                                    strokeWidth: 1.8
                                    strokeColor: app.textPrimary
                                    svgPath: "M18 6 L6 18 M6 6 L18 18"
                                }
                                MouseArea {
                                    id: closeMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: Qt.quit()
                                }
                            }
                        }
                    }

                    Flickable {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        contentWidth: width
                        contentHeight: pageBody.implicitHeight + 44
                        clip: true

                        Column {
                            id: pageBody
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.margins: 24
                            spacing: 16

                            // APPEARANCE
                            Column {
                                visible: app.activePage === "appearance"
                                width: parent.width; spacing: 14

                                Rectangle {
                                    width: parent.width; height: 112; radius: 12; color: app.cardBg; border.width: 1; border.color: app.rimColor
                                    Row {
                                        anchors.centerIn: parent; spacing: 18
                                        Repeater {
                                            model: [
                                                { label: "Light", dark: false, dyn: true, bg: "#F5F5F7", bar: "#FFFFFF" },
                                                { label: "Dark", dark: true, dyn: true, bg: "#1C1C1E", bar: "#2C2C2E" },
                                                { label: "Auto / Custom", dark: app.isDarkTheme, dyn: false, bg: app.themeSurfaceSolid, bar: app.themeAccent }
                                            ]
                                            delegate: Column {
                                                required property var modelData
                                                readonly property bool active: modelData.dyn ? (app.dynamicTheme && app.isDarkTheme === modelData.dark) : !app.dynamicTheme
                                                spacing: 6
                                                Rectangle {
                                                    width: 108; height: 64; radius: 10; color: modelData.bg
                                                    border.width: active ? 2.5 : 1; border.color: active ? app.themeAccent : app.rimColor
                                                    Rectangle { anchors.centerIn: parent; width: 68; height: 34; radius: 6; color: modelData.bar; border.width: 1; border.color: app.rimColor }
                                                    MouseArea {
                                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                        onClicked: modelData.dyn ? app.pushTheme(modelData.dark, true, app.customHue) : app.pushTheme(app.isDarkTheme, false, app.customHue)
                                                    }
                                                }
                                                Text { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.label; color: app.textPrimary; font.family: app.uiFont; font.pixelSize: 11; font.weight: active ? Font.DemiBold : Font.Normal }
                                            }
                                        }
                                    }
                                }

                                Rectangle {
                                    width: parent.width; height: 56; radius: 12; color: app.cardBg; border.width: 1; border.color: app.rimColor
                                    RowLayout {
                                        anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 16
                                        Text { Layout.fillWidth: true; text: "Accent Color"; color: app.textPrimary; font.family: app.uiFont; font.pixelSize: 13; font.weight: Font.Medium }
                                        Row {
                                            spacing: 10
                                            Repeater {
                                                model: [
                                                    { hue: 211, hex: "#0A84FF" }, { hue: 270, hex: "#AF52DE" }, { hue: 330, hex: "#FF2D55" },
                                                    { hue: 38, hex: "#FF9500" }, { hue: 142, hex: "#34C759" }, { hue: 215, hex: "#8E8E93" }
                                                ]
                                                delegate: Rectangle {
                                                    required property var modelData
                                                    width: 22; height: 22; radius: 11; color: modelData.hex
                                                    border.width: !app.dynamicTheme && Math.abs(app.customHue - modelData.hue) < 10 ? 2.5 : 1
                                                    border.color: "#FFFFFF"
                                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: app.pushTheme(app.isDarkTheme, false, modelData.hue) }
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            // WALLPAPER
                            Column {
                                visible: app.activePage === "wallpaper"
                                width: parent.width; spacing: 14
                                RowLayout {
                                    width: parent.width
                                    Row {
                                        spacing: 8
                                        Repeater {
                                            model: [{ id: "desktop", label: "Desktop" }, { id: "lockscreen", label: "Lock Screen" }]
                                            delegate: Rectangle {
                                                required property var modelData
                                                readonly property bool active: app.wallpaperTarget === modelData.id
                                                height: 30; width: 112; radius: 8
                                                color: active ? app.themeAccent : app.pillBg
                                                Text { anchors.centerIn: parent; text: modelData.label; color: active ? "#FFFFFF" : app.textPrimary; font.family: app.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold }
                                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: app.wallpaperTarget = modelData.id }
                                            }
                                        }
                                    }
                                    Item { Layout.fillWidth: true }
                                    Rectangle {
                                        height: 30; width: 130; radius: 8; color: app.themeAccent
                                        Text { anchors.centerIn: parent; text: "+ Add Photo"; color: "#FFFFFF"; font.family: app.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: app.pushAction("addWallpaper") }
                                    }
                                }
                                Grid {
                                    width: parent.width; columns: 3; columnSpacing: 12; rowSpacing: 12
                                    Rectangle {
                                        readonly property bool isLock: app.wallpaperTarget === "lockscreen"
                                        readonly property bool active: isLock ? (app.activeLockWallpaper === "unsplash") : !app.hasCustomWallpaper
                                        width: (pageBody.width - 24) / 3; height: 94; radius: 10; color: app.cardBg
                                        border.width: active ? 2.5 : 1; border.color: active ? app.themeAccent : app.rimColor
                                        Text { anchors.centerIn: parent; text: parent.isLock ? "Unsplash Default" : "Theme Auto"; color: app.textPrimary; font.family: app.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: app.pushWallpaper(app.wallpaperTarget, app.wallpaperTarget === "lockscreen" ? "unsplash" : "auto") }
                                    }
                                    Repeater {
                                        model: app.wallpapers
                                        delegate: Rectangle {
                                            required property var modelData
                                            readonly property bool active: app.wallpaperTarget === "lockscreen" ? (modelData.path === app.activeLockWallpaper) : (app.hasCustomWallpaper && modelData.path === app.activeWallpaper)
                                            width: (pageBody.width - 24) / 3; height: 94; radius: 10; color: app.cardBg; clip: true
                                            Image { anchors.fill: parent; anchors.margins: 2; source: "file://" + modelData.path; fillMode: Image.PreserveAspectCrop; asynchronous: true }
                                            Rectangle { anchors.fill: parent; radius: 10; color: "transparent"; border.width: active ? 2.5 : 1; border.color: active ? app.themeAccent : app.rimColor }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: app.pushWallpaper(app.wallpaperTarget, modelData.path) }
                                        }
                                    }
                                }
                            }

                            // DOCK & DESKTOP
                            Column {
                                visible: app.activePage === "dock"
                                width: parent.width; spacing: 12

                                Rectangle {
                                    width: parent.width; height: dockCardCol.implicitHeight + 24; radius: 12; color: app.cardBg; border.width: 1; border.color: app.rimColor
                                    Column {
                                        id: dockCardCol
                                        anchors.fill: parent; anchors.margins: 14; spacing: 12

                                        RowLayout {
                                            width: parent.width
                                            Text { Layout.fillWidth: true; text: "Dock Visibility"; color: app.textPrimary; font.family: app.uiFont; font.pixelSize: 13; font.weight: Font.Medium }
                                            Row {
                                                spacing: 6
                                                Repeater {
                                                    model: [{ id: "always", l: "Always" }, { id: "autohide", l: "Auto Hide" }, { id: "dodge", l: "Dodge" }, { id: "below", l: "Below" }]
                                                    delegate: Rectangle {
                                                        required property var modelData
                                                        readonly property bool active: app.dockVisibility === modelData.id
                                                        height: 26; width: 68; radius: 7
                                                        color: active ? app.themeAccent : app.pillBg
                                                        Text { anchors.centerIn: parent; text: modelData.l; color: active ? "#FFFFFF" : app.textPrimary; font.family: app.uiFont; font.pixelSize: 11 }
                                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { app.dockVisibility = modelData.id; app.pushDock(); } }
                                                    }
                                                }
                                            }
                                        }

                                        Rectangle { width: parent.width; height: 1; color: app.rimColor }

                                        RowLayout {
                                            width: parent.width
                                            Text { Layout.fillWidth: true; text: "Merged to Bottom Edge"; color: app.textPrimary; font.family: app.uiFont; font.pixelSize: 13; font.weight: Font.Medium }
                                            AppleSwitch { checked: !app.dockFloating; onToggled: v => { app.dockFloating = !v; app.pushDock(); } }
                                        }

                                        Rectangle { width: parent.width; height: 1; color: app.rimColor }

                                        RowLayout {
                                            width: parent.width
                                            Text { Layout.fillWidth: true; text: "Translucent Glass"; color: app.textPrimary; font.family: app.uiFont; font.pixelSize: 13; font.weight: Font.Medium }
                                            AppleSwitch { checked: app.dockTranslucent; onToggled: v => { app.dockTranslucent = v; app.pushDock(); } }
                                        }

                                        Rectangle { width: parent.width; height: 1; color: app.rimColor }

                                        RowLayout {
                                            width: parent.width
                                            Text { Layout.fillWidth: true; text: "Magnification"; color: app.textPrimary; font.family: app.uiFont; font.pixelSize: 13; font.weight: Font.Medium }
                                            AppleSwitch { checked: app.dockMagnify; onToggled: v => { app.dockMagnify = v; app.pushDock(); } }
                                        }

                                        Rectangle { width: parent.width; height: 1; color: app.rimColor }

                                        RowLayout {
                                            width: parent.width
                                            Text { Layout.fillWidth: true; text: "Icon Size (" + app.dockIconSize + " px)"; color: app.textPrimary; font.family: app.uiFont; font.pixelSize: 13; font.weight: Font.Medium }
                                            Rectangle { width: 28; height: 26; radius: 7; color: app.pillBg; Text { anchors.centerIn: parent; text: "−"; color: app.textPrimary } MouseArea { anchors.fill: parent; onClicked: { app.dockIconSize = Math.max(36, app.dockIconSize - 4); app.pushDock(); } } }
                                            Rectangle { width: 28; height: 26; radius: 7; color: app.pillBg; Text { anchors.centerIn: parent; text: "+"; color: app.textPrimary } MouseArea { anchors.fill: parent; onClicked: { app.dockIconSize = Math.min(68, app.dockIconSize + 4); app.pushDock(); } } }
                                        }
                                    }
                                }
                            }

                            // WI-FI
                            Column {
                                visible: app.activePage === "wifi"
                                width: parent.width; spacing: 12
                                Rectangle {
                                    width: parent.width; height: 52; radius: 12; color: app.cardBg; border.width: 1; border.color: app.rimColor
                                    RowLayout {
                                        anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 16
                                        Text { Layout.fillWidth: true; text: "Wi-Fi"; color: app.textPrimary; font.family: app.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold }
                                        AppleSwitch { checked: app.wifiEnabled; onToggled: v => Quickshell.execDetached(["nmcli", "radio", "wifi", v ? "on" : "off"]) }
                                    }
                                }
                                Repeater {
                                    model: app.wifiNetworks
                                    delegate: Rectangle {
                                        required property var modelData
                                        width: parent.width; height: 42; radius: 10; color: modelData.active ? app.accentSoft : app.cardBg; border.width: 1; border.color: app.rimColor
                                        Text { anchors.verticalCenter: parent.verticalCenter; anchors.left: parent.left; anchors.leftMargin: 14; text: modelData.ssid + (modelData.active ? "  ·  Connected" : ""); color: app.textPrimary; font.family: app.uiFont; font.pixelSize: 12 }
                                    }
                                }
                            }

                            // BLUETOOTH
                            Column {
                                visible: app.activePage === "bluetooth"
                                width: parent.width; spacing: 12
                                Rectangle {
                                    width: parent.width; height: 52; radius: 12; color: app.cardBg; border.width: 1; border.color: app.rimColor
                                    RowLayout {
                                        anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 16
                                        Text { Layout.fillWidth: true; text: "Bluetooth"; color: app.textPrimary; font.family: app.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold }
                                        AppleSwitch { checked: app.btPowered; onToggled: v => Quickshell.execDetached(["bluetoothctl", "power", v ? "on" : "off"]) }
                                    }
                                }
                            }

                            // SOUND
                            Column {
                                visible: app.activePage === "sound"
                                width: parent.width; spacing: 12
                                Rectangle {
                                    width: parent.width; height: 56; radius: 12; color: app.cardBg; border.width: 1; border.color: app.rimColor
                                    RowLayout {
                                        anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 16; spacing: 10
                                        Text { Layout.fillWidth: true; text: "Output Volume: " + Math.round((app.audioSink?.audio?.volume ?? 0.5) * 100) + "%"; color: app.textPrimary; font.family: app.uiFont; font.pixelSize: 13; font.weight: Font.Medium }
                                        Rectangle { width: 64; height: 28; radius: 8; color: app.pillBg; Text { anchors.centerIn: parent; text: "− 10%"; color: app.textPrimary; font.pixelSize: 11 } MouseArea { anchors.fill: parent; onClicked: Quickshell.execDetached(["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", "10%-"]) } }
                                        Rectangle { width: 64; height: 28; radius: 8; color: app.pillBg; Text { anchors.centerIn: parent; text: "+ 10%"; color: app.textPrimary; font.pixelSize: 11 } MouseArea { anchors.fill: parent; onClicked: Quickshell.execDetached(["wpctl", "set-volume", "-l", "1.0", "@DEFAULT_AUDIO_SINK@", "10%+"]) } }
                                    }
                                }
                            }

                            // DISPLAYS
                            Column {
                                visible: app.activePage === "displays"
                                width: parent.width; spacing: 12
                                Rectangle {
                                    width: parent.width; height: 56; radius: 12; color: app.cardBg; border.width: 1; border.color: app.rimColor
                                    RowLayout {
                                        anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 16; spacing: 8
                                        Text { Layout.fillWidth: true; text: "Brightness: " + app.brightnessPct + "%"; color: app.textPrimary; font.family: app.uiFont; font.pixelSize: 13; font.weight: Font.Medium }
                                        Repeater {
                                            model: [25, 50, 75, 100]
                                            delegate: Rectangle {
                                                required property int modelData
                                                width: 50; height: 28; radius: 8; color: Math.abs(app.brightnessPct - modelData) < 12 ? app.themeAccent : app.pillBg
                                                Text { anchors.centerIn: parent; text: modelData + "%"; color: Math.abs(app.brightnessPct - modelData) < 12 ? "#FFFFFF" : app.textPrimary; font.pixelSize: 11 }
                                                MouseArea { anchors.fill: parent; onClicked: Quickshell.execDetached(["brightnessctl", "set", modelData + "%"]) }
                                            }
                                        }
                                    }
                                }
                            }

                            // KEYBOARD & MOUSE
                            Column {
                                visible: app.activePage === "input"
                                width: parent.width; spacing: 12
                                Rectangle {
                                    width: parent.width; height: 104; radius: 12; color: app.cardBg; border.width: 1; border.color: app.rimColor
                                    Column {
                                        anchors.fill: parent; anchors.margins: 14; spacing: 12
                                        RowLayout {
                                            width: parent.width
                                            Text { Layout.fillWidth: true; text: "Natural Scrolling"; color: app.textPrimary; font.family: app.uiFont; font.pixelSize: 13 }
                                            AppleSwitch { checked: app.naturalScroll; onToggled: v => { app.naturalScroll = v; app.pushBehavior(); } }
                                        }
                                        Rectangle { width: parent.width; height: 1; color: app.rimColor }
                                        RowLayout {
                                            width: parent.width
                                            Text { Layout.fillWidth: true; text: "Tap to Click"; color: app.textPrimary; font.family: app.uiFont; font.pixelSize: 13 }
                                            AppleSwitch { checked: app.tapToClick; onToggled: v => { app.tapToClick = v; app.pushBehavior(); } }
                                        }
                                    }
                                }
                            }

                            // LOCK SCREEN
                            Column {
                                visible: app.activePage === "lockscreen"
                                width: parent.width; spacing: 12
                                Rectangle {
                                    width: parent.width; height: 56; radius: 12; color: app.cardBg; border.width: 1; border.color: app.rimColor
                                    RowLayout {
                                        anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 16; spacing: 10
                                        Text { Layout.fillWidth: true; text: "Lock Screen Wallpaper: " + (app.activeLockWallpaper === "unsplash" ? "Unsplash Default" : "Custom"); color: app.textPrimary; font.family: app.uiFont; font.pixelSize: 13 }
                                        Rectangle { width: 100; height: 30; radius: 8; color: app.themeAccent; Text { anchors.centerIn: parent; text: "Lock Now"; color: "#FFFFFF"; font.pixelSize: 12; font.weight: Font.DemiBold } MouseArea { anchors.fill: parent; onClicked: app.pushAction("lock") } }
                                    }
                                }
                            }

                            // DATE & TIME
                            Column {
                                visible: app.activePage === "datetime"
                                width: parent.width; spacing: 12
                                Rectangle {
                                    width: parent.width; height: 52; radius: 12; color: app.cardBg; border.width: 1; border.color: app.rimColor
                                    RowLayout {
                                        anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 16
                                        Text { Layout.fillWidth: true; text: "24-Hour Time"; color: app.textPrimary; font.family: app.uiFont; font.pixelSize: 13 }
                                        AppleSwitch { checked: app.use24HourClock; onToggled: v => { app.use24HourClock = v; app.pushBehavior(); } }
                                    }
                                }
                            }

                            // ABOUT
                            Column {
                                visible: app.activePage === "about"
                                width: parent.width; spacing: 12
                                Rectangle {
                                    width: parent.width; height: 140; radius: 12; color: app.cardBg; border.width: 1; border.color: app.rimColor
                                    Column {
                                        anchors.fill: parent; anchors.margins: 16; spacing: 8
                                        Text { text: "Arcade Linux — Arcade Candy Desktop"; color: app.textPrimary; font.family: app.uiFont; font.pixelSize: 15; font.weight: Font.Bold }
                                        Text { text: "Kernel: " + app.systemKernel; color: app.textMuted; font.family: app.uiFont; font.pixelSize: 12 }
                                        Text { text: "Chip / CPU: " + app.systemCpuModel; color: app.textMuted; font.family: app.uiFont; font.pixelSize: 12 }
                                        Text { text: "Live Load: CPU " + app.cpuText + "  ·  RAM " + app.ramText; color: app.textMuted; font.family: app.uiFont; font.pixelSize: 12 }
                                    }
                                }
                            }

                            // SESSION & POWER
                            Column {
                                visible: app.activePage === "power"
                                width: parent.width; spacing: 12
                                Row {
                                    spacing: 10
                                    Repeater {
                                        model: [{ l: "Lock Screen", a: "lock" }, { l: "Change Session", a: "session" }, { l: "Restart", a: "reboot" }, { l: "Shut Down", a: "poweroff" }]
                                        delegate: Rectangle {
                                            required property var modelData
                                            width: 124; height: 36; radius: 10; color: app.cardBg; border.width: 1; border.color: app.rimColor
                                            Text { anchors.centerIn: parent; text: modelData.l; color: app.textPrimary; font.family: app.uiFont; font.pixelSize: 12; font.weight: Font.Medium }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: app.pushAction(modelData.a) }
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
