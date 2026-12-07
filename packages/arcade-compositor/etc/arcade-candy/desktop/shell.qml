import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Services.Notifications
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import Quickshell.Wayland
import "menu" as Menu
import "wallpaper" as Wallpaper
import "topbar" as Topbar
import "desktop_icons" as DesktopIcons
import "menu" as Menu
import "spotlight" as Spotlight
import "dock" as Dock
import "modals" as Modals

ShellRoot {
    id: root

    readonly property string uiFont: {
        const installed = Qt.fontFamilies();
        for (const f of ["SF Pro Display", "SF Pro Text", "Inter", "Noto Sans"]) {
            if (installed.indexOf(f) >= 0)
                return f;
        }
        return "sans-serif";
    }

    // Dynamic wallpaper-adaptive + custom Liquid Glass palette (Light theme default)
    property bool isDarkTheme: false
    property bool dynamicTheme: true
    property real customHue: 38
    property color themeSurfaceSolid: isDarkTheme ? "#1D1114" : "#F4F2EE"
    property color themeAccent: "#F59E0B"
    Behavior on themeSurfaceSolid { ColorAnimation { duration: 380; easing.type: Easing.OutCubic } }
    Behavior on themeAccent { ColorAnimation { duration: 380; easing.type: Easing.OutCubic } }

    readonly property color themeSurface: Qt.rgba(themeSurfaceSolid.r, themeSurfaceSolid.g, themeSurfaceSolid.b, 0.92)
    readonly property color themeSurfaceBorder: Qt.rgba(themeAccent.r, themeAccent.g, themeAccent.b, 0.30)
    readonly property color themeRim: isDarkTheme ? "#29FFFFFF" : "#22000000"
    readonly property color themePillBg: isDarkTheme ? "#22FFFFFF" : "#14000000"
    readonly property color themePillHover: isDarkTheme ? "#38FFFFFF" : "#24000000"
    readonly property color themeTextPrimary: isDarkTheme ? "#F8FAFC" : "#181416"
    readonly property color themeTextMuted: isDarkTheme ? "#CBD5E1" : "#57534E"
    readonly property color themeAccentSoft: Qt.rgba(themeAccent.r, themeAccent.g, themeAccent.b, 0.22)

    // Resizable dock icon size (scroll wheel over dock adjusts between 36 and 68 px)
    property int dockIconSize: 48
    property bool dockMenuOpen: false
    property var dockMenuItem: null
    property int dockMenuIndex: -1
    property real dockMenuX: -1
    property bool dockSettingsOpen: false
    property bool dockFloating: false
    property bool dockTranslucent: true
    property bool dockShowBadge: true
    property string dockAlign: "center" // "center" | "left" | "right"
    property string dockWidthMode: "fit" // "fit" | "fill"
    property string dockVisibility: "dodge" // "always" | "autohide" | "dodge" | "below"
    property bool dockEdgeHovered: false
    property bool dockMagnify: true
    property var dockPreviewItem: null
    property bool dockPreviewOpen: false
    property var launchingApps: ({})

    function markAppLaunching(key) {
        if (!key) return;
        const k = key.toLowerCase();
        const next = Object.assign({}, root.launchingApps);
        next[k] = Date.now() + 2600;
        root.launchingApps = next;
    }

    Timer {
        interval: 400
        repeat: true
        running: Object.keys(root.launchingApps).length > 0
        onTriggered: {
            const now = Date.now();
            const next = {};
            let changed = false;
            for (const k in root.launchingApps) {
                if (root.launchingApps[k] > now) next[k] = root.launchingApps[k];
                else changed = true;
            }
            if (changed) root.launchingApps = next;
        }
    }

    // Modal popup state (type: "error" | "warning" | "info" | "success")
    property bool errorModalOpen: false
    property string errorModalType: "error"
    property string errorModalTitle: ""
    property string errorModalMessage: ""

    // Desktop right-click context menu & input prompt modal
    property bool desktopMenuOpen: false
    property real desktopMenuX: 0
    property real desktopMenuY: 0
    property var desktopMenuEntry: null
    property bool promptModalOpen: false
    property string promptModalTitle: ""
    property string promptModalValue: ""
    property string promptModalMode: ""
    property string promptModalTargetPath: ""
    property string promptModalIcon: "/usr/share/icons/ArcadeCandy/folders/blue.png"

    // Trash confirmation modal
    property bool confirmModalOpen: false
    property string confirmModalTitle: ""
    property string confirmModalMessage: ""
    property string confirmModalTargetPath: ""
    property var confirmModalTargets: []

    // Properties modal
    property bool propsModalOpen: false
    property var propsModalData: ({})

    function showModal(type, title, message) {
        root.errorModalType = type || "error";
        root.errorModalTitle = title || "";
        root.errorModalMessage = message || "";
        root.errorModalOpen = true;
    }

    // Desktop icons state (~/Desktop)
    property var desktopEntries: []
    property string selectedDesktopPath: ""
    property var selectedDesktopPaths: []
    property int desktopIconSize: 48
    property var desktopPositions: ({})
    property bool promptFolderPickerExpanded: false
    property string desktopSortBy: "name" // "name" | "type"
    property string desktopArrange: "columns" // "columns" | "rows"
    property bool desktopShowPreviews: true

    // Folder Preview Popup state
    property bool folderPreviewOpen: false
    property string folderPreviewPath: ""
    property string folderPreviewTitle: ""
    property real folderPreviewX: 0
    property real folderPreviewY: 0
    property var folderPreviewItems: []

    Process {
        id: desktopPosLoadProc
        command: ["sh", "-c", "cat \"$HOME/.config/arcade-candy/desktop-positions.json\" 2>/dev/null || true"]
        stdout: StdioCollector {
            onStreamFinished: {
                const raw = text.trim();
                if (!raw) return;
                try {
                    const parsed = JSON.parse(raw);
                    if (parsed && typeof parsed === "object")
                        root.desktopPositions = parsed;
                } catch (e) {}
            }
        }
        Component.onCompleted: running = true
    }

    Process {
        id: propsProc
        property var pendingEntry: null
        stdout: StdioCollector {
            onStreamFinished: {
                const p = text.trim().split("|");
                const e = propsProc.pendingEntry || ({});
                root.propsModalData = {
                    label: e.label || "",
                    iconPath: e.iconPath || "",
                    kind: e.kind || "file",
                    path: e.path || "",
                    sizeStr: p[0] || "—",
                    contentsStr: p[1] || "—",
                    modifiedStr: p[2] || "—",
                    fsType: p[3] || "—",
                    freeStr: p[4] || "—",
                    usedPct: parseFloat(p[5] || "0") || 0
                };
                root.propsModalOpen = true;
            }
        }
    }

    function openDesktopProperties(entry) {
        if (!entry || !entry.path) return;
        propsProc.pendingEntry = entry;
        const esc = entry.path.replace(/'/g, "'\\''");
        propsProc.command = [
            "sh", "-c",
            "p='" + esc + "'; " +
            "sz=$(du -sh \"$p\" 2>/dev/null | cut -f1); " +
            "if [ -d \"$p\" ]; then " +
            "  fc=$(find \"$p\" -mindepth 1 -maxdepth 1 -type f 2>/dev/null | wc -l); " +
            "  dc=$(find \"$p\" -mindepth 1 -maxdepth 1 -type d 2>/dev/null | wc -l); " +
            "  cnt=\"$fc files, $dc sub-folders\"; " +
            "else cnt='Single file'; fi; " +
            "mod=$(stat -c '%y' \"$p\" 2>/dev/null | cut -d. -f1); " +
            "fst=$(df -T \"$p\" 2>/dev/null | awk 'NR==2{print $2}'); " +
            "avail=$(df -h \"$p\" 2>/dev/null | awk 'NR==2{printf \"%s free of %s (%s used)\", $4, $2, $5}'); " +
            "pct=$(df \"$p\" 2>/dev/null | awk 'NR==2{gsub(/%/, \"\", $5); print $5}'); " +
            "printf '%s|%s|%s|%s|%s|%s' \"$sz\" \"$cnt\" \"$mod\" \"$fst\" \"$avail\" \"$pct\""
        ];
        propsProc.running = true;
    }

    function saveDesktopPositions() {
        const esc = JSON.stringify(root.desktopPositions || {}).replace(/'/g, "'\\''");
        Quickshell.execDetached(["sh", "-c", "mkdir -p \"$HOME/.config/arcade-candy\" && printf '%s' '" + esc + "' > \"$HOME/.config/arcade-candy/desktop-positions.json\""]);
    }

    function computeDesktopLayout(entries, saved, canvasW, canvasH, iconSz, arrangeMode) {
        const cellW = Math.max(98, iconSz + 52);
        const cellH = Math.max(102, iconSz + 54);
        const stepX = cellW + 12;
        const stepY = cellH + 10;
        const maxRows = Math.max(1, Math.floor((Math.max(200, canvasH) - 20) / stepY));
        const maxCols = Math.max(1, Math.floor((Math.max(200, canvasW) - 20) / stepX));
        const placed = [];
        const result = {};

        // First record all saved positions
        for (let i = 0; i < entries.length; i++) {
            const p = entries[i].path;
            const s = saved ? saved[p] : null;
            if (s && typeof s.x === "number" && typeof s.y === "number") {
                const cx = Math.max(0, Math.min(Math.max(0, canvasW - cellW), s.x));
                const cy = Math.max(0, Math.min(Math.max(0, canvasH - cellH), s.y));
                result[p] = { x: cx, y: cy };
                placed.push({ x: cx, y: cy });
            }
        }

        // Assign free grid slots to any entry without a saved position
        let slot = 0;
        for (let i = 0; i < entries.length; i++) {
            const p = entries[i].path;
            if (result[p]) continue;
            while (slot < 500) {
                const gx = arrangeMode === "rows"
                    ? (slot % maxCols) * stepX
                    : Math.floor(slot / maxRows) * stepX;
                const gy = arrangeMode === "rows"
                    ? Math.floor(slot / maxCols) * stepY
                    : (slot % maxRows) * stepY;
                slot++;
                let collides = false;
                for (let k = 0; k < placed.length; k++) {
                    if (Math.abs(placed[k].x - gx) < cellW * 0.65 && Math.abs(placed[k].y - gy) < cellH * 0.65) {
                        collides = true;
                        break;
                    }
                }
                if (!collides) {
                    result[p] = { x: gx, y: gy };
                    placed.push({ x: gx, y: gy });
                    break;
                }
            }
        }
        return result;
    }

    // Live system & connectivity state
    property string cpuText: "0%"
    property string ramText: "0%"
    property string gpuText: "0%"
    property bool hasGpu: false
    property int cpuTemp: 0
    property bool hasTemp: false
    property int brightnessPct: 100
    property bool hasBrightness: false
    property string netLabel: "Offline"
    property bool wifiUp: false
    property bool hasWifi: false
    property bool wifiEnabled: true
    property bool ethUp: false
    property bool btPowered: false
    property bool hasBluetooth: false
    property bool isLiveBoot: false
    property var wifiNetworks: []
    property var installedApps: []
    property string appSearchQuery: ""
    property string spotlightQuery: ""
    readonly property string currentUser: Quickshell.env("USER") || "arcade"
    property string userAvatarPath: ""

    // Fluid popup states & startup appear animation
    property bool systemMenuOpen: false
    property bool hasArcadeConnect: false
    property bool arcadeConnectEnabled: false
    property bool dndEnabled: false
    property bool osdOpen: false
    property string osdType: "volume"
    property int osdValue: 0
    property bool osdMuted: false
    property bool _osdReady: false

    function showOsd(kind, val, muted) {
        root.osdType = kind || "volume";
        root.osdValue = Math.max(0, Math.min(100, Math.round(val || 0)));
        root.osdMuted = Boolean(muted);
        root.osdOpen = true;
        osdHideTimer.restart();
    }

    Timer {
        id: osdHideTimer
        interval: 1500
        repeat: false
        onTriggered: root.osdOpen = false
    }

    Timer {
        interval: 1800
        running: true
        repeat: false
        onTriggered: root._osdReady = true
    }

    onVolPctChanged: if (root._osdReady) root.showOsd("volume", root.volPct, root.volMuted)
    onVolMutedChanged: if (root._osdReady) root.showOsd("volume", root.volPct, root.volMuted)
    onBrightnessPctChanged: if (root._osdReady) root.showOsd("brightness", root.brightnessPct, false)

    IpcHandler {
        target: "arcade-osd"
        function show(kind: string, val: int, muted: bool): void {
            root.showOsd(kind, val, muted);
        }
        function showCapslock(): void {
            capslockProbeProc.running = true;
        }
    }

    Process {
        id: capslockProbeProc
        command: ["sh", "-c", "cat /sys/class/leds/*capslock*/brightness 2>/dev/null | head -n1"]
        stdout: StdioCollector {
            onStreamFinished: {
                const state = parseInt(text.trim(), 10) > 0 ? 1 : 0;
                root.showOsd("capslock", state, false);
            }
        }
    }
    property bool controlMenuOpen: false
    property bool powerMenuOpen: false
    property bool powerConfirmOpen: false
    property string pendingPowerAction: ""
    property int powerCountdown: 30
    property var notifications: []
    property var notificationHistory: []
    property var notifRemaining: ({})
    property bool notifHovered: false
    property var activeDownloads: []
    property int nextNotifId: 1
    property string activeHudTab: "performance"
    property bool statsHudOpen: false
    property bool statsTriggerHovered: false
    property bool statsPanelHovered: false
    property bool controlTriggerHovered: false
    property bool controlPanelHovered: false
    property bool appMenuOpen: false
    property bool spotlightOpen: false
    property bool settingsOpen: false
    property real animScale: 0.25
    property bool use24HourClock: false
    property bool naturalScroll: true
    property bool tapToClick: true
    property string kbLayout: "us"
    property bool wobblyWindows: true
    property string systemKernel: ""
    property string systemCpuModel: ""
    property int launcherSelectedIndex: 0
    property int spotlightSelectedIndex: 0
    property string launcherCategory: "All"
    readonly property var launcherCategories: ["All", "Utilities", "Productivity", "Internet", "Creativity", "Games", "Other"]
    readonly property string defaultLightWallpaper: "/usr/share/wallpapers/ArcadeCandy/arcade-light.jpg"
    readonly property string defaultDarkWallpaper: "/usr/share/wallpapers/ArcadeCandy/arcade-dark.jpg"
    property bool hasCustomWallpaper: false
    property string wallpaperTarget: "desktop" // "desktop" | "lockscreen"
    property string activeLockWallpaper: "unsplash"
    property int wallpaperSelectedIndex: 0
    property var wallpapers: []
    property string activeWallpaper: defaultLightWallpaper
    readonly property bool isWallpaperMode: root.spotlightQuery.trim().toLowerCase() === "wallpaper"
    readonly property bool isThemeMode: root.spotlightQuery.trim().toLowerCase() === "theme"
    property string themeProbeRequest: ""
    property real uiEnter: 0.0

    readonly property var launcherCommands: {
        const cmds = [
            { isCommand: true, name: "Arcade Connect", desc: "Pair devices, transfer files, and sync notifications", action: "connect", iconName: "pair", svg: "M10 13 A5 5 0 0 0 17.54 13.54 L20.54 10.54 A5 5 0 0 0 13.47 3.47 L11.75 5.18 M14 11 A5 5 0 0 0 6.46 10.46 L3.46 13.46 A5 5 0 0 0 10.53 20.53 L12.24 18.82" },
            { isCommand: true, name: "System Settings", desc: "Customize Theme, Wallpaper, Dock, Display, Mouse & System", action: "settings", svg: "M12 15 A3 3 0 1 0 12 9 A3 3 0 1 0 12 15 M19.4 15 A1.65 1.65 0 0 0 19.73 16.82 L19.79 16.88 A2 2 0 1 1 16.96 19.71 L16.9 19.65 A1.65 1.65 0 0 0 15.08 19.32 A1.65 1.65 0 0 0 14.08 20.82 L14.08 21 A2 2 0 1 1 10.08 21 L10.08 20.91 A1.65 1.65 0 0 0 9 19.4 A1.65 1.65 0 0 0 7.18 19.73 L7.12 19.79 A2 2 0 1 1 4.29 16.96 L4.35 16.9 A1.65 1.65 0 0 0 4.68 15.08 A1.65 1.65 0 0 0 3.18 14.08 L3 14.08 A2 2 0 1 1 3 10.08 L3.09 10.08 A1.65 1.65 0 0 0 4.6 9 A1.65 1.65 0 0 0 4.27 7.18 L4.21 7.12 A2 2 0 1 1 7.04 4.29 L7.1 4.35 A1.65 1.65 0 0 0 8.92 4.68 A1.65 1.65 0 0 0 9.92 3.18 L9.92 3 A2 2 0 1 1 13.92 3 L13.92 3.09 A1.65 1.65 0 0 0 15 4.6 A1.65 1.65 0 0 0 16.82 4.27 L16.88 4.21 A2 2 0 1 1 19.71 7.04 L19.65 7.1 A1.65 1.65 0 0 0 19.32 8.92 A1.65 1.65 0 0 0 20.82 9.92 L21 9.92 A2 2 0 1 1 21 13.92 L20.91 13.92 A1.65 1.65 0 0 0 19.4 15 Z" },
            { isCommand: true, name: "Mouse & Touchpad", desc: "Pointer speed, cursor size, natural scrolling, tap to click, keyboard layout", action: "settings:input", svg: "M12 2 A6 6 0 0 0 6 8 L6 16 A6 6 0 0 0 18 16 L18 8 A6 6 0 0 0 12 2 Z M12 6 L12 10" },
            { isCommand: true, name: "Display & Monitor", desc: "Screen resolution, refresh rate, scale, and brightness settings", action: "settings:displays", svg: "M2 4 L22 4 L22 17 L2 17 Z M8 21 L16 21 M12 17 L12 21" },
            { isCommand: true, name: "Sound & Volume", desc: "Output audio volume and mute settings", action: "settings:sound", svg: "M11 5 L6 9 L2 9 L2 15 L6 15 L11 19 Z M15.5 8.5 A5 5 0 0 1 15.5 15.5" },
            { isCommand: true, name: "Wi-Fi & Internet", desc: "Wireless networks and Wi-Fi radio settings", action: "settings:wifi", svg: "M5 12.55 A11 11 0 0 1 19 12.55 M8.53 16.11 A6 6 0 0 1 15.47 16.11 M12 20 L12.01 20" },
            { isCommand: true, name: "Bluetooth", desc: "Bluetooth radio and paired devices", action: "settings:bluetooth", svg: "M6.5 6.5 L17.5 17.5 L12 22 L12 2 L17.5 6.5 L6.5 17.5" },
            { isCommand: true, name: "Appearance & Style", desc: "Color scheme, light/dark mode, and accent color", action: "settings:appearance", svg: "M12 2 A10 10 0 0 0 12 22 A2 2 0 0 0 14 20 L14 19 A2 2 0 0 1 16 17 L18 17 A4 4 0 0 0 22 13 A10 10 0 0 0 12 2 Z" },
            { isCommand: true, name: "Animations & Wobbly", desc: "Animation speed, magic lamp minimize, and wobbly windows", action: "settings:animations", svg: "M5 3 L19 12 L5 21 Z" },
            { isCommand: true, name: "Desktop & Dock", desc: "Dock visibility, alignment, magnification, and icon size", action: "settings:dock", svg: "M4 5 L20 5 L20 19 L4 19 Z M4 15 L20 15" },
            { isCommand: true, name: "Date & Time", desc: "24-hour clock and time format settings", action: "settings:datetime", svg: "M12 2 A10 10 0 1 0 12 22 A10 10 0 1 0 12 2 Z M12 6 L12 12 L16 14" },
            { isCommand: true, name: "About this System", desc: "OS, kernel, CPU, memory, and hardware information", action: "settings:about", svg: "M12 2 A10 10 0 1 0 12 22 A10 10 0 1 0 12 2 Z M12 16 L12 12 M12 8 L12.01 8" },
            { isCommand: true, name: "Lock Screen", desc: "Lock the current Wayland session", action: "lock", svg: "M 6 11 L 18 11 L 18 20 L 6 20 Z M 8 11 L 8 7 A 4 4 0 0 1 16 7 L 16 11" },
            { isCommand: true, name: "Change Session", desc: "Return to the greetd login greeter", action: "session", svg: "M9 21 L5 21 A2 2 0 0 1 3 19 L3 5 A2 2 0 0 1 5 3 L9 3 M16 17 L21 12 L16 7 M21 12 L9 12" },
            { isCommand: true, name: "Theme & Colors", desc: "Color picker, dynamic wallpaper palette, Light/Dark mode", action: "theme", svg: "M12 2 A10 10 0 0 0 12 22 A2 2 0 0 0 14 20 L14 19 A2 2 0 0 1 16 17 L18 17 A4 4 0 0 0 22 13 A10 10 0 0 0 12 2 Z" },
            { isCommand: true, name: "Wallpaper", desc: "Browse desktop wallpapers or add your own", action: "wallpaper", svg: "M4 5 L20 5 L20 19 L4 19 Z M8.5 10 A1.5 1.5 0 1 0 8.5 10.01 M20 15 L15 10 L5 19" },
            { isCommand: true, name: "Light Mode", desc: "Switch desktop & GTK color scheme to light", action: "light", svg: "M12 7 A5 5 0 1 0 12 17 A5 5 0 1 0 12 7 M12 2 L12 4 M12 20 L12 22 M2 12 L4 12 M20 12 L22 12" },
            { isCommand: true, name: "Dark Mode", desc: "Switch desktop & GTK color scheme to dark", action: "dark", svg: "M21 12.79 A9 9 0 1 1 11.21 3 A7 7 0 0 0 21 12.79 Z" },
            { isCommand: true, name: "Restart", desc: "Reboot the system", action: "reboot", svg: "M23 4 L23 10 L17 10 M20.49 15 A9 9 0 1 1 18.37 5.64 L23 10" },
            { isCommand: true, name: "Shut Down", desc: "Power off the system", action: "poweroff", svg: "M18.36 6.64 A9 9 0 1 1 5.64 6.64 M12 2 L12 12" }
        ];
        if (root.isLiveBoot)
            cmds.unshift({ isCommand: true, name: "Install Arcade OS", desc: "Launch the Calamares system installer", action: "install", svg: "M12 3 L12 15 M7 10 L12 15 L17 10 M4 19 L20 19" });
        return cmds;
    }

    function openThemePicker() {
        root.closeAllPopups();
        root.spotlightQuery = "theme";
        root.spotlightOpen = true;
    }

    function saveThemePrefs() {
        const mode = root.dynamicTheme ? "dynamic" : "custom";
        const dark = root.isDarkTheme ? "1" : "0";
        Quickshell.execDetached(["sh", "-c",
            "mkdir -p \"$HOME/.config/arcade-candy\" && printf '%s|%s|%s|%s' \"" + mode + "\" \"" + dark + "\" \"" + root.themeSurfaceSolid + "\" \"" + root.themeAccent + "\" > \"$HOME/.config/arcade-candy/theme\""
        ]);
    }

    function setCustomAccentHue(hueDeg) {
        root.dynamicTheme = false;
        root.customHue = Math.max(0, Math.min(360, hueDeg));
        root.themeAccent = root.hslToHex(root.customHue, 0.80, root.isDarkTheme ? 0.60 : 0.48);
        root.themeSurfaceSolid = root.hslToHex(root.customHue, root.isDarkTheme ? 0.24 : 0.14, root.isDarkTheme ? 0.095 : 0.94);
        root.saveThemePrefs();
    }

    function syncSystemTheme(dark) {
        const scheme = dark ? "prefer-dark" : "prefer-light";
        const gtkTheme = dark ? "Adwaita-dark" : "Adwaita";
        const pref = dark ? "1" : "0";
        Quickshell.execDetached(["sh", "-c",
            "gsettings set org.gnome.desktop.interface color-scheme '" + scheme + "' >/dev/null 2>&1; " +
            "gsettings set org.gnome.desktop.interface gtk-theme '" + gtkTheme + "' >/dev/null 2>&1; " +
            "gsettings set org.gnome.desktop.interface icon-theme 'ArcadeCandy' >/dev/null 2>&1; " +
            "for d in \"$HOME/.config/gtk-3.0\" \"$HOME/.config/gtk-4.0\"; do " +
            "  mkdir -p \"$d\"; " +
            "  if [ -f \"$d/settings.ini\" ]; then " +
            "    grep -v '^gtk-application-prefer-dark-theme=' \"$d/settings.ini\" > \"$d/settings.ini.tmp\" && mv \"$d/settings.ini.tmp\" \"$d/settings.ini\"; " +
            "  else " +
            "    printf '[Settings]\\n' > \"$d/settings.ini\"; " +
            "  fi; " +
            "  printf 'gtk-application-prefer-dark-theme=%s\\n' '" + pref + "' >> \"$d/settings.ini\"; " +
            "done"
        ]);
    }

    function setLightDarkMode(dark) {
        root.isDarkTheme = dark;
        root.themeSurfaceSolid = root.hslToHex(root.customHue, dark ? 0.24 : 0.14, dark ? 0.095 : 0.94);
        root.themeAccent = root.hslToHex(root.customHue, 0.80, dark ? 0.60 : 0.48);
        root.syncSystemTheme(dark);
        if (!root.hasCustomWallpaper) {
            root.activeWallpaper = dark ? root.defaultDarkWallpaper : root.defaultLightWallpaper;
            Quickshell.execDetached(["sh", "-c", "(pkill -x swaybg || killall -q swaybg || kill $(pidof swaybg)) >/dev/null 2>&1 || true"]);
        }
        if (root.dynamicTheme)
            root.updateAdaptiveTheme(root.activeWallpaper);
        else
            root.setCustomAccentHue(root.customHue);
    }

    function openWallpaperPicker() {
        root.closeAllPopups();
        root.spotlightQuery = "wallpaper";
        root.wallpaperSelectedIndex = 0;
        for (let i = 0; i < root.wallpapers.length; i++) {
            if (root.wallpapers[i].path === root.activeWallpaper) {
                root.wallpaperSelectedIndex = i;
                break;
            }
        }
        root.spotlightOpen = true;
        if (!wallpapersProc.running)
            wallpapersProc.running = true;
    }

    function hslToHex(h, s, l) {
        const c = (1 - Math.abs(2 * l - 1)) * s;
        const x = c * (1 - Math.abs((h / 60) % 2 - 1));
        const m = l - c / 2;
        let r = 0, g = 0, b = 0;
        if (h < 60) { r = c; g = x; }
        else if (h < 120) { r = x; g = c; }
        else if (h < 180) { g = c; b = x; }
        else if (h < 240) { g = x; b = c; }
        else if (h < 300) { r = x; b = c; }
        else { r = c; b = x; }
        const toHex = v => Math.round((v + m) * 255).toString(16).padStart(2, "0");
        return "#" + toHex(r) + toHex(g) + toHex(b);
    }

    function rgbToHsl(r, g, b) {
        r /= 255; g /= 255; b /= 255;
        const max = Math.max(r, g, b), min = Math.min(r, g, b);
        const l = (max + min) / 2;
        if (max === min) return [0, 0, l];
        const d = max - min;
        const s = l > 0.5 ? d / (2 - max - min) : d / (max + min);
        let h = 0;
        if (max === r) h = (g - b) / d + (g < b ? 6 : 0);
        else if (max === g) h = (b - r) / d + 2;
        else h = (r - g) / d + 4;
        return [h * 60, s, l];
    }

    function updateAdaptiveTheme(path) {
        if (!path || !root.dynamicTheme) return;
        root.themeProbeRequest = "";
        root.themeProbeRequest = "file://" + path;
    }

    function setWallpaper(path) {
        if (!path) return;
        root.hasCustomWallpaper = true;
        root.activeWallpaper = path;
        Quickshell.execDetached(["sh", "-c",
            "mkdir -p \"$HOME/.config/arcade-candy\" && printf '%s' \"" + path + "\" > \"$HOME/.config/arcade-candy/wallpaper\"; " +
            "(pkill -x swaybg || killall -q swaybg || kill $(pidof swaybg)) >/dev/null 2>&1 || true"
        ]);
    }

    function resetDesktopWallpaper() {
        root.hasCustomWallpaper = false;
        root.activeWallpaper = root.isDarkTheme ? root.defaultDarkWallpaper : root.defaultLightWallpaper;
        Quickshell.execDetached(["sh", "-c",
            "rm -f \"$HOME/.config/arcade-candy/wallpaper\"; " +
            "(pkill -x swaybg || killall -q swaybg || kill $(pidof swaybg)) >/dev/null 2>&1 || true"
        ]);
        root.updateAdaptiveTheme(root.activeWallpaper);
    }

    function setLockWallpaper(path) {
        const val = path || "unsplash";
        root.activeLockWallpaper = val;
        Quickshell.execDetached(["sh", "-c",
            "mkdir -p \"$HOME/.config/arcade-candy\" && printf '%s' \"" + val + "\" > \"$HOME/.config/arcade-candy/lock-wallpaper\"; " +
            "qs ipc -p /etc/arcade-candy/lock/shell.qml call arcade-lock syncWallpaper >/dev/null 2>&1 || true"
        ]);
    }

    function mapDesktopCategory(rawCats) {
        const c = (rawCats || "").toLowerCase();
        if (c.indexOf("utility") !== -1 || c.indexOf("utilities") !== -1 || c.indexOf("system") !== -1 || c.indexOf("settings") !== -1)
            return "Utilities";
        if (c.indexOf("office") !== -1 || c.indexOf("development") !== -1 || c.indexOf("education") !== -1 || c.indexOf("science") !== -1)
            return "Productivity";
        if (c.indexOf("network") !== -1 || c.indexOf("web") !== -1 || c.indexOf("internet") !== -1)
            return "Internet";
        if (c.indexOf("graphics") !== -1 || c.indexOf("audiovideo") !== -1 || c.indexOf("audio") !== -1 || c.indexOf("video") !== -1)
            return "Creativity";
        if (c.indexOf("game") !== -1)
            return "Games";
        return "Other";
    }

    readonly property var launcherApps: {
        const q = root.appSearchQuery.trim().toLowerCase();
        return root.installedApps.filter(a => {
            if (root.launcherCategory !== "All" && a.category !== root.launcherCategory)
                return false;
            if (!q) return true;
            return a.name.toLowerCase().indexOf(q) !== -1 || (a.desc && a.desc.toLowerCase().indexOf(q) !== -1);
        });
    }

    readonly property var launcherSearchCmds: {
        const q = root.appSearchQuery.trim().toLowerCase();
        if (!q) return [];
        return root.launcherCommands.filter(c =>
            c.name.toLowerCase().indexOf(q) !== -1 || c.desc.toLowerCase().indexOf(q) !== -1
        );
    }

    readonly property var spotlightResults: {
        const q = root.spotlightQuery.trim().toLowerCase();
        const apps = q
            ? root.installedApps.filter(a =>
                a.name.toLowerCase().indexOf(q) !== -1 || (a.desc && a.desc.toLowerCase().indexOf(q) !== -1)
              )
            : root.installedApps;
        const cmds = q
            ? root.launcherCommands.filter(c =>
                c.name.toLowerCase().indexOf(q) !== -1 || c.desc.toLowerCase().indexOf(q) !== -1
              )
            : root.launcherCommands;
        return apps.concat(cmds);
    }

    function executeLauncherItem(item) {
        if (!item) return;
        if (item.isCommand && item.action === "wallpaper") {
            root.openWallpaperPicker();
            return;
        }
        if (item.isCommand && item.action === "theme") {
            root.openThemePicker();
            return;
        }
        if (item.isCommand && item.action === "settings") {
            root.toggleSettings();
            return;
        }
        if (item.isCommand && item.action && item.action.indexOf("settings:") === 0) {
            const pageId = item.action.slice(9);
            root.closeAllPopups();
            Quickshell.execDetached(["arcade-settings", "--page", pageId]);
            return;
        }
        root.appMenuOpen = false;
        root.spotlightOpen = false;
        root.settingsOpen = false;
        root.appSearchQuery = "";
        root.spotlightQuery = "";
        if (item.isCommand) {
            if (item.action === "lock") root.triggerLock();
            else if (item.action === "connect") { root.arcadeConnectEnabled = true; root.launchArcadeConnect(); }
            else if (item.action === "sleep") Quickshell.execDetached(["systemctl", "suspend"]);
            else if (item.action === "session" || item.action === "reboot" || item.action === "poweroff") root.requestPowerAction(item.action);
            else if (item.action === "install") root.launchCalamaresInstaller("Install Arcade OS");
            else if (item.action === "light") root.setLightDarkMode(false);
            else if (item.action === "dark") root.setLightDarkMode(true);
            return;
        }
        if (!item.isCommand && (item.desktopFile === "arcade-settings.desktop" || (item.execCmd || "").indexOf("arcade-settings") !== -1)) {
            root.toggleSettings();
            return;
        }
        Quickshell.execDetached(["sh", "-c", "gtk-launch \"" + item.desktopFile + "\" >/dev/null 2>&1 || nohup " + item.execCmd + " >/dev/null 2>&1 &"]);
    }

    function toggleLauncher() {
        const next = !root.appMenuOpen;
        root.closeAllPopups();
        root.appSearchQuery = "";
        root.launcherCategory = "All";
        root.launcherSelectedIndex = 0;
        root.appMenuOpen = next;
        if (next && !installedAppsProc.running)
            installedAppsProc.running = true;
        if (next && !userInfoProc.running)
            userInfoProc.running = true;
    }

    function toggleSettings() {
        root.closeAllPopups();
        const tls = root.liveToplevels || [];
        for (let i = 0; i < tls.length; i++) {
            const t = (tls[i].title || "").toLowerCase();
            if (t.indexOf("system settings") !== -1) {
                tls[i].minimized = false;
                tls[i].activate();
                return;
            }
        }
        Quickshell.execDetached(["arcade-settings"]);
    }

    function toggleSpotlight() {
        const next = !root.spotlightOpen;
        root.closeAllPopups();
        root.spotlightQuery = "";
        root.spotlightSelectedIndex = 0;
        root.spotlightOpen = next;
        if (next && !installedAppsProc.running)
            installedAppsProc.running = true;
        if (next && root.wallpapers.length === 0 && !wallpapersProc.running)
            wallpapersProc.running = true;
    }

    // Discover system + user wallpapers and current selection
    Process {
        id: wallpapersProc
        command: [
            "sh", "-c",
            "mkdir -p \"$HOME/Pictures/Wallpapers\"; " +
            "cur=''; [ -f \"$HOME/.config/arcade-candy/wallpaper\" ] && cur=$(cat \"$HOME/.config/arcade-candy/wallpaper\" 2>/dev/null); " +
            "lcur='unsplash'; [ -f \"$HOME/.config/arcade-candy/lock-wallpaper\" ] && lcur=$(cat \"$HOME/.config/arcade-candy/lock-wallpaper\" 2>/dev/null); " +
            "echo \"ACTIVE|$cur\"; " +
            "echo \"LOCK|$lcur\"; " +
            "for f in /usr/share/wallpapers/ArcadeCandy/* \"$HOME/Pictures/Wallpapers\"/*; do " +
            "  [ -f \"$f\" ] || continue; " +
            "  case \"${f,,}\" in *.png|*.jpg|*.jpeg|*.webp) name=$(basename \"$f\" | sed 's/\\.[^.]*$//'); printf '%s\\t%s\\n' \"$name\" \"$f\";; esac; " +
            "done"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n");
                const list = [];
                for (let i = 0; i < lines.length; i++) {
                    const line = lines[i].trim();
                    if (!line) continue;
                    if (line.startsWith("ACTIVE|")) {
                        const cur = line.slice(7).trim();
                        if (cur) {
                            root.hasCustomWallpaper = true;
                            root.activeWallpaper = cur;
                        } else {
                            root.hasCustomWallpaper = false;
                            root.activeWallpaper = root.isDarkTheme ? root.defaultDarkWallpaper : root.defaultLightWallpaper;
                        }
                        root.updateAdaptiveTheme(root.activeWallpaper);
                        continue;
                    }
                    if (line.startsWith("LOCK|")) {
                        const lcur = line.slice(5).trim();
                        root.activeLockWallpaper = lcur || "unsplash";
                        continue;
                    }
                    const p = line.split("\t");
                    if (p.length >= 2)
                        list.push({ name: p[0], path: p[1] });
                }
                root.wallpapers = list;
            }
        }
        Component.onCompleted: running = true
    }

    // Native file picker to copy a user's custom image into ~/Pictures/Wallpapers and apply it
    Process {
        id: addWallpaperProc
        command: [
            "sh", "-c",
            "mkdir -p \"$HOME/Pictures/Wallpapers\"; " +
            "picked=''; " +
            "if command -v zenity >/dev/null 2>&1; then " +
            "  picked=$(zenity --file-selection --title=\"Select Wallpaper\" --file-filter=\"Images | *.png *.jpg *.jpeg *.webp\" 2>/dev/null || true); " +
            "elif command -v kdialog >/dev/null 2>&1; then " +
            "  picked=$(kdialog --getopenfilename \"$HOME\" \"*.png *.jpg *.jpeg *.webp\" 2>/dev/null || true); " +
            "elif command -v python3 >/dev/null 2>&1; then " +
            "  picked=$(python3 -c 'import tkinter as tk, tkinter.filedialog as fd; r=tk.Tk(); r.withdraw(); print(fd.askopenfilename(filetypes=[(\"Images\", \"*.png *.jpg *.jpeg *.webp\")]))' 2>/dev/null || true); " +
            "fi; " +
            "if [ -n \"$picked\" ] && [ -f \"$picked\" ]; then " +
            "  dest=\"$HOME/Pictures/Wallpapers/$(basename \"$picked\")\"; " +
            "  cp -f \"$picked\" \"$dest\" && echo \"$dest\"; " +
            "fi"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const dest = text.trim();
                if (dest) {
                    if (root.wallpaperTarget === "lockscreen")
                        root.setLockWallpaper(dest);
                    else
                        root.setWallpaper(dest);
                    if (!wallpapersProc.running)
                        wallpapersProc.running = true;
                }
            }
        }
    }

    IpcHandler {
        target: "arcade-launcher"
        function toggle(): void {
            root.toggleLauncher();
        }
    }

    IpcHandler {
        target: "arcade-spotlight"
        function toggle(): void {
            root.toggleSpotlight();
        }
    }

    IpcHandler {
        target: "arcade-settings"
        function toggle(): void {
            root.toggleSettings();
        }
        function getState(): string {
            return JSON.stringify({
                isDarkTheme: root.isDarkTheme,
                dynamicTheme: root.dynamicTheme,
                customHue: root.customHue,
                themeSurfaceSolid: root.themeSurfaceSolid.toString(),
                themeAccent: root.themeAccent.toString(),
                activeWallpaper: root.activeWallpaper,
                hasCustomWallpaper: root.hasCustomWallpaper,
                activeLockWallpaper: root.activeLockWallpaper,
                wallpaperTarget: root.wallpaperTarget,
                wallpapers: root.wallpapers,
                dockAlign: root.dockAlign,
                dockWidthMode: root.dockWidthMode,
                dockVisibility: root.dockVisibility,
                dockTranslucent: root.dockTranslucent,
                dockFloating: root.dockFloating,
                dockMagnify: root.dockMagnify,
                dockIconSize: root.dockIconSize,
                animScale: root.animScale,
                use24HourClock: root.use24HourClock,
                desktopIconSizeMode: root.desktopIconSizeMode,
                desktopSortMode: root.desktopSortMode,
                naturalScroll: root.naturalScroll,
                tapToClick: root.tapToClick,
                kbLayout: root.kbLayout,
                wobblyWindows: root.wobblyWindows,
                currentUser: root.currentUser,
                userAvatarPath: root.userAvatarPath,
                cpuText: root.cpuText,
                ramText: root.ramText,
                brightnessPct: root.brightnessPct,
                wifiEnabled: root.wifiEnabled,
                wifiUp: root.wifiUp,
                btPowered: root.btPowered,
                wifiNetworks: root.wifiNetworks,
                systemKernel: root.systemKernel,
                systemCpuModel: root.systemCpuModel
            });
        }
        function setTheme(dark: bool, dynamic: bool, hue: real): void {
            root.dynamicTheme = dynamic;
            root.customHue = hue;
            if (dynamic) {
                root.setLightDarkMode(dark);
            } else {
                root.isDarkTheme = dark;
                root.syncSystemTheme(dark);
                root.setCustomAccentHue(hue);
            }
        }
        function setWallpaperTarget(target: string, path: string): void {
            root.wallpaperTarget = target;
            if (target === "lockscreen") {
                root.setLockWallpaper(path || "unsplash");
            } else {
                if (!path || path === "auto")
                    root.resetDesktopWallpaper();
                else
                    root.setWallpaper(path);
            }
        }
        function setDock(align: string, widthMode: string, vis: string, translucent: bool, floating: bool, magnify: bool, iconSize: int): void {
            root.dockAlign = align;
            root.dockWidthMode = widthMode;
            root.dockVisibility = vis;
            root.dockTranslucent = translucent;
            root.dockFloating = floating;
            root.dockMagnify = magnify;
            root.dockIconSize = iconSize;
        }
        function setBehavior(animScale: real, use24h: bool, iconSizeMode: string, sortMode: string, natScroll: bool, tapClick: bool, kb: string, wobbly: bool): void {
            root.animScale = animScale;
            root.use24HourClock = use24h;
            root.desktopIconSizeMode = iconSizeMode;
            if (root.desktopSortMode !== sortMode) {
                root.desktopSortMode = sortMode;
                root.refreshDesktopNow();
            }
            root.naturalScroll = natScroll;
            root.tapToClick = tapClick;
            root.kbLayout = kb;
            root.wobblyWindows = wobbly;
        }
        function action(name: string): void {
            if (name === "addWallpaper") {
                if (!addWallpaperProc.running) addWallpaperProc.running = true;
            } else if (name === "scanWifi") {
                root.scanWifi();
            } else if (name === "refreshWallpapers") {
                if (!wallpapersProc.running) wallpapersProc.running = true;
            } else {
                root.executeLauncherItem({ isCommand: true, action: name });
            }
        }
    }

    Component.onCompleted: uiEnterAnim.start()

    NumberAnimation {
        id: uiEnterAnim
        target: root
        property: "uiEnter"
        from: 0.0
        to: 1.0
        duration: 240
        easing.type: Easing.OutCubic
    }

    readonly property var audioSink: Pipewire.defaultAudioSink
    readonly property bool hasBattery: UPower.displayDevice.isLaptopBattery
    readonly property int batteryPct: Math.round((UPower.displayDevice.percentage || 0) * 100)
    readonly property bool batteryCharging: UPower.displayDevice.state === UPowerDeviceState.Charging || UPower.displayDevice.state === UPowerDeviceState.FullyCharged
    readonly property int volPct: audioSink && audioSink.audio ? Math.round((audioSink.audio.volume || 0) * 100) : 0
    readonly property bool volMuted: audioSink && audioSink.audio ? Boolean(audioSink.audio.muted) : false
    readonly property var activePlayer: {
        const players = Mpris.players.values;
        if (!players || players.length === 0) return null;
        for (let i = 0; i < players.length; i++) {
            if (players[i].isPlaying) return players[i];
        }
        return players[0];
    }

    PwObjectTracker {
        objects: root.audioSink ? [root.audioSink] : []
    }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    property var pinnedApps: [
        { appClass: "org.gnome.Nautilus", execCmd: "nautilus", title: "Files", iconPath: "/usr/share/icons/ArcadeCandy/dark/files.png" },
        { appClass: "org.gnome.Console", execCmd: "kgx", title: "Console", iconPath: "/usr/share/icons/ArcadeCandy/dark/terminal.png" },
        { appClass: "firefox", execCmd: "firefox", title: "Firefox", iconPath: "/usr/share/icons/ArcadeCandy/dark/firefox.png" },
        { appClass: "arcade-connect", execCmd: "arcade-connect", title: "Connect", iconPath: "/usr/share/icons/ArcadeCandy/dark/Connect.png" },
        { appClass: "arcade-settings", execCmd: "arcade-settings", title: "Settings", iconPath: "/usr/share/icons/ArcadeCandy/dark/settings.png" }
    ]
    readonly property var liveToplevels: ToplevelManager.toplevels.values
    readonly property var dockItems: buildDockItems(pinnedApps, liveToplevels, installedApps, desktopEntries)
    readonly property var activeToplevel: {
        const tls = liveToplevels || [];
        for (let i = 0; i < tls.length; i++) {
            if (tls[i] && tls[i].activated) return tls[i];
        }
        return null;
    }
    readonly property bool isAppMaximized: Boolean(activeToplevel && (activeToplevel.maximized || activeToplevel.fullscreen))
    readonly property string activeAppName: {
        if (!activeToplevel) return "";
        const raw = (activeToplevel.appId || "").toLowerCase();
        if (raw.indexOf("nautilus") !== -1) return "Files";
        if (raw.indexOf("console") !== -1 || raw === "kgx") return "Console";
        if (raw.indexOf("firefox") !== -1) return "Firefox";
        const id = (activeToplevel.appId || "").split(".").pop();
        if (!id) return "";
        return id.charAt(0).toUpperCase() + id.slice(1);
    }

    // Check saved theme preference, gsettings dark/light mode, and live-boot flag at startup
    Process {
        id: envCheckProc
        command: ["sh", "-c", "dark=0; if command -v gsettings >/dev/null 2>&1 && gsettings get org.gnome.desktop.interface color-scheme 2>/dev/null | grep -qi 'dark'; then dark=1; fi; live=0; [ -d /run/archiso ] && live=1; th=''; [ -f \"$HOME/.config/arcade-candy/theme\" ] && th=$(cat \"$HOME/.config/arcade-candy/theme\" 2>/dev/null); echo \"$dark|$live|$th\""]
        stdout: StdioCollector {
            onStreamFinished: {
                const p = text.trim().split("|");
                if (p.length >= 2) {
                    root.isDarkTheme = (p[0] === "1");
                    root.isLiveBoot = (p[1] === "1");
                }
                if (p.length >= 4 && (p[2] === "dynamic" || p[2] === "custom")) {
                    root.dynamicTheme = (p[2] === "dynamic");
                    root.isDarkTheme = (p[3] === "1");
                }
                if (p.length >= 6 && p[2] === "custom") {
                    root.themeSurfaceSolid = p[4];
                    root.themeAccent = p[5];
                }
                if (!root.hasCustomWallpaper) {
                    root.activeWallpaper = root.isDarkTheme ? root.defaultDarkWallpaper : root.defaultLightWallpaper;
                    root.updateAdaptiveTheme(root.activeWallpaper);
                }
                root.syncSystemTheme(root.isDarkTheme);
            }
        }
        Component.onCompleted: running = true
    }

    // Poll CPU, RAM, brightness, Wi-Fi, and Bluetooth status
    Process {
        id: sysStatsProc
        command: [
            "sh", "-c",
            "used_pct=$(awk '/cpu /{printf \"%d\", ($2+$4)*100/($2+$4+$5)}' /proc/stat 2>/dev/null || echo 0); " +
            "mem=$(free -m 2>/dev/null | awk '/Mem:/{printf \"%d%%\", $3*100/$2}'); " +
            "bri=-1; if command -v brightnessctl >/dev/null 2>&1; then bri=$(brightnessctl -m 2>/dev/null | cut -d, -f4 | tr -d '%'); fi; " +
            "wifi=0; has_wifi=0; eth=0; ssid=''; wifi_en=0; " +
            "for d in /sys/class/net/*; do " +
            "  [ -d \"$d/wireless\" ] && has_wifi=1 && [ \"$(cat \"$d/operstate\" 2>/dev/null)\" = \"up\" ] && wifi=1; " +
            "  [ ! -d \"$d/wireless\" ] && [ \"$(basename \"$d\")\" != \"lo\" ] && [ \"$(cat \"$d/operstate\" 2>/dev/null)\" = \"up\" ] && eth=1; " +
            "done; " +
            "if command -v nmcli >/dev/null 2>&1; then " +
            "  [ \"$(nmcli radio wifi 2>/dev/null)\" = \"enabled\" ] && wifi_en=1; " +
            "  [ \"$wifi\" = \"1\" ] && ssid=$(nmcli -t -f ACTIVE,SSID dev wifi 2>/dev/null | awk -F: '$1==\"yes\"{print $2; exit}'); " +
            "fi; " +
            "if [ -z \"$ssid\" ] && [ \"$wifi\" = \"1\" ] && command -v iwgetid >/dev/null 2>&1; then ssid=$(iwgetid -r 2>/dev/null); fi; " +
            "has_bt=0; bt_on=0; if [ -d /sys/class/bluetooth ] && ls /sys/class/bluetooth/hci* >/dev/null 2>&1; then has_bt=1; if command -v bluetoothctl >/dev/null 2>&1 && bluetoothctl show 2>/dev/null | grep -q 'Powered: yes'; then bt_on=1; fi; fi; " +
            "gpu=-1; for g in /sys/class/drm/card*/device/gpu_busy_percent; do [ -f \"$g\" ] && gpu=$(cat \"$g\" 2>/dev/null) && break; done; " +
            "if [ \"$gpu\" = \"-1\" ] && command -v nvidia-smi >/dev/null 2>&1; then gpu=$(nvidia-smi --query-gpu=utilization.gpu --format=csv,noheader,nounits 2>/dev/null | head -n1 | tr -d ' '); fi; " +
            "temp=-1; for h in /sys/class/hwmon/hwmon*; do n=$(cat \"$h/name\" 2>/dev/null); case \"$n\" in coretemp|k10temp|zenpower|cpu_thermal|acpitz) t=$(cat \"$h/temp1_input\" 2>/dev/null); [ -n \"$t\" ] && temp=$((t/1000)) && break ;; esac; done; " +
            "if [ \"$temp\" = \"-1\" ]; then for z in /sys/class/thermal/thermal_zone*/temp; do [ -f \"$z\" ] && t=$(cat \"$z\" 2>/dev/null) && [ \"$t\" -gt 1000 ] 2>/dev/null && temp=$((t/1000)) && break; done; fi; " +
            "has_ac=0; command -v arcade-connect >/dev/null 2>&1 && has_ac=1; " +
            "echo \"${used_pct}|${mem}|${bri}|${wifi}|${eth}|${ssid}|${wifi_en}|${has_bt}|${bt_on}|${has_wifi}|${gpu}|${temp}|${has_ac}\""
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const p = text.trim().split("|");
                if (p.length < 9) return;
                root.cpuText = (p[0] || "0") + "%";
                root.ramText = p[1] || "0%";
                const b = parseInt(p[2], 10);
                if (!isNaN(b) && b >= 0) {
                    root.hasBrightness = true;
                    root.brightnessPct = b;
                } else {
                    root.hasBrightness = false;
                }
                root.wifiUp = p[3] === "1";
                root.ethUp = p[4] === "1";
                const ssid = (p[5] || "").trim();
                root.wifiEnabled = p[6] === "1";
                root.hasBluetooth = p[7] === "1";
                root.btPowered = p[8] === "1";
                root.hasWifi = p.length > 9 ? (p[9] === "1") : root.wifiUp;
                if (p.length > 12) root.hasArcadeConnect = (p[12] === "1");
                const gv = p.length > 10 ? parseInt(p[10], 10) : -1;
                if (!isNaN(gv) && gv >= 0) {
                    root.hasGpu = true;
                    root.gpuText = gv + "%";
                } else {
                    root.hasGpu = false;
                }
                const tv = p.length > 11 ? parseInt(p[11], 10) : -1;
                if (!isNaN(tv) && tv > 0) {
                    root.hasTemp = true;
                    root.cpuTemp = tv;
                } else {
                    root.hasTemp = false;
                }
                if (root.wifiUp)
                    root.netLabel = ssid.length > 0 ? ssid : "Wi-Fi";
                else if (root.ethUp)
                    root.netLabel = "Wired";
                else
                    root.netLabel = root.wifiEnabled ? "Disconnected" : "Wi-Fi Off";
            }
        }
    }

    Timer {
        running: true
        repeat: true
        triggeredOnStart: false
        interval: 15000
        onTriggered: {
            if (!sysStatsProc.running)
                sysStatsProc.running = true;
        }
    }

    // Scan nearby Wi-Fi networks when control menu opens
    Process {
        id: wifiScanProc
        command: ["sh", "-c", "command -v nmcli >/dev/null 2>&1 && nmcli -t -f IN-USE,SSID,SIGNAL dev wifi list 2>/dev/null | awk -F: 'NF>=3 && $2!=\"\"{print $1\"|\"$2\"|\"$3}' | head -n 6"]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n");
                const list = [];
                const seen = {};
                for (let i = 0; i < lines.length; i++) {
                    const p = lines[i].split("|");
                    if (p.length < 3 || !p[1] || seen[p[1]]) continue;
                    seen[p[1]] = true;
                    list.push({ active: p[0] === "*", ssid: p[1], signal: parseInt(p[2], 10) || 0 });
                }
                root.wifiNetworks = list;
            }
        }
    }

    // Discover ~/Desktop entries (avoid duplicating Calamares if a .desktop installer already exists)
    Process {
        id: desktopEntriesProc
        command: [
            "sh", "-c",
            "find_icon() { " +
            "  n=\"$1\"; [ -z \"$n\" ] && return; " +
            "  if [ -f \"$n\" ]; then echo \"$n\"; return; fi; " +
            "  for dir in /usr/share/icons/hicolor/128x128/apps /usr/share/icons/hicolor/64x64/apps /usr/share/icons/hicolor/48x48/apps /usr/share/icons/hicolor/scalable/apps /usr/share/icons/Adwaita/scalable/apps /usr/share/icons/Adwaita/48x48/apps /usr/share/pixmaps; do " +
            "    for ext in png svg; do " +
            "      if [ -f \"$dir/$n.$ext\" ]; then echo \"$dir/$n.$ext\"; return; fi; " +
            "    done; " +
            "  done; " +
            "}; " +
            "d=\"$HOME/Desktop\"; has_inst=0; " +
            "if [ -d \"$d\" ]; then " +
            "  for f in \"$d\"/*; do " +
            "    [ -e \"$f\" ] || continue; " +
            "    b=$(basename \"$f\"); " +
            "    kind='file'; label=\"$b\"; iconPath=''; " +
            "    if [ -d \"$f\" ]; then " +
            "      kind='dir'; " +
            "      if [ -f \"$f/.directory\" ]; then " +
            "        ficon=$(awk -F= '/^Icon=/{print $2; exit}' \"$f/.directory\" 2>/dev/null); " +
            "        iconPath=$(find_icon \"$ficon\"); " +
            "      fi; " +
            "      [ -z \"$iconPath\" ] && iconPath='/usr/share/icons/ArcadeCandy/folders/blue.png'; " +
            "    elif [ \"${b##*.}\" = 'desktop' ]; then " +
            "      kind='app'; " +
            "      dname=$(awk -F= '/^Name=/{print $2; exit}' \"$f\" 2>/dev/null); " +
            "      [ -n \"$dname\" ] && label=\"$dname\"; " +
            "      dicon=$(awk -F= '/^Icon=/{print $2; exit}' \"$f\" 2>/dev/null); " +
            "      iconPath=$(find_icon \"$dicon\"); " +
            "    fi; " +
            "    low=$(printf '%s %s' \"$b\" \"$label\" | tr 'A-Z' 'a-z'); " +
            "    case \"$low\" in *calamares*|*installer*|*install\\ arcade*) has_inst=1; kind='installer'; [ -z \"$iconPath\" ] && iconPath=$(find_icon calamares) ;; esac; " +
            "    printf '%s\\t%s\\t%s\\t%s\\n' \"$kind\" \"$label\" \"$f\" \"$iconPath\"; " +
            "  done; " +
            "fi; " +
            "tdir=\"$HOME/.local/share/Trash/files\"; " +
            "if [ -d \"$tdir\" ] && [ -n \"$(ls -A \"$tdir\" 2>/dev/null)\" ]; then " +
            "  printf 'trash\\tTrash\\tarcade://trash\\t/usr/share/icons/ArcadeCandy/dark/trash-full.png\\n'; " +
            "else " +
            "  printf 'trash\\tTrash\\tarcade://trash\\t/usr/share/icons/ArcadeCandy/dark/trash-empty.png\\n'; " +
            "fi; " +
            "if [ \"$has_inst\" -eq 0 ] && [ -d /run/archiso ] && [ -x /usr/bin/calamares ]; then " +
            "  cicon=$(find_icon calamares); " +
            "  [ -z \"$cicon\" ] && [ -f /usr/share/calamares/branding/arcade/logo.png ] && cicon=/usr/share/calamares/branding/arcade/logo.png; " +
            "  [ -z \"$cicon\" ] && [ -f /usr/share/calamares/branding/arcade/arcade-logo.png ] && cicon=/usr/share/calamares/branding/arcade/arcade-logo.png; " +
            "  printf 'installer\\tInstall Arcade OS\\tarcade://installer\\t%s\\n' \"$cicon\"; " +
            "fi"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n");
                const list = [];
                for (let i = 0; i < lines.length; i++) {
                    const line = lines[i].trim();
                    if (!line) continue;
                    const p = line.split("\t");
                    if (p.length < 3) continue;
                    list.push({
                        kind: p[0],
                        label: p[1],
                        path: p[2],
                        iconPath: p.length >= 4 ? p[3] : ""
                    });
                }
                // Keep Trash first (at top), then Installer, then folders/files sorted by desktopSortBy
                list.sort((a, b) => {
                    if (a.kind === "trash" && b.kind !== "trash") return -1;
                    if (b.kind === "trash" && a.kind !== "trash") return 1;
                    if (a.kind === "installer" && b.kind !== "installer") return -1;
                    if (b.kind === "installer" && a.kind !== "installer") return 1;
                    if (root.desktopSortBy === "type" && a.kind !== b.kind) {
                        if (a.kind === "dir") return -1;
                        if (b.kind === "dir") return 1;
                    }
                    return (a.label || "").localeCompare(b.label || "");
                });
                root.desktopEntries = list;
            }
        }
    }

    Timer {
        running: true
        repeat: true
        triggeredOnStart: false
        interval: 30000
        onTriggered: {
            if (!desktopEntriesProc.running)
                desktopEntriesProc.running = true;
        }
    }

    // One-shot deferred startup poll so UI renders instantaneously on frame 1
    Timer {
        running: true
        repeat: false
        interval: 900
        onTriggered: {
            if (!sysStatsProc.running) sysStatsProc.running = true;
            if (!desktopEntriesProc.running) desktopEntriesProc.running = true;
        }
    }

    // Discover pinned dock apps (custom saved list or default Terminal, Browser, Files, Settings)
    Process {
        id: pinnedAppsProc
        command: [
            "sh", "-c",
            "cfg=\"$HOME/.config/arcade-candy/dock-pinned.json\"; " +
            "if [ -f \"$cfg\" ]; then echo \"JSON:$(cat \"$cfg\")\"; exit 0; fi; " +
            "for entry in " +
            "'org.gnome.Nautilus|nautilus|Files|/usr/share/icons/ArcadeCandy/dark/files.png' " +
            "'thunar|thunar|Files|/usr/share/icons/ArcadeCandy/dark/files.png' " +
            "'org.gnome.Console|kgx|Console|/usr/share/icons/ArcadeCandy/dark/terminal.png' " +
            "'firefox|firefox|Firefox|/usr/share/icons/ArcadeCandy/dark/firefox.png' " +
            "'chromium|chromium|Chromium|/usr/share/icons/ArcadeCandy/dark/chromium.png' " +
            "'brave-browser|brave|Brave|/usr/share/icons/ArcadeCandy/dark/brave.png' " +
            "'arcade-connect|arcade-connect|Connect|/usr/share/icons/ArcadeCandy/dark/Connect.png' " +
            "'arcade-settings|arcade-settings|Settings|/usr/share/icons/ArcadeCandy/dark/settings.png'; do " +
            "  IFS='|' read -r cls bin name iconPath <<EOF\n$entry\nEOF\n" +
            "  if [ \"$bin\" = \"arcade-settings\" ] || command -v \"$bin\" >/dev/null 2>&1; then " +
            "    echo \"$cls|$bin|$name|$iconPath\"; " +
            "  fi; " +
            "done"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const raw = text.trim();
                if (raw.indexOf("JSON:") === 0) {
                    try {
                        const parsed = JSON.parse(raw.slice(5));
                        if (Array.isArray(parsed) && parsed.length > 0) {
                            root.pinnedApps = parsed;
                            return;
                        }
                    } catch (e) {}
                }
                const lines = raw.split("\n");
                const list = [];
                const seenNames = {};
                for (let i = 0; i < lines.length; i++) {
                    const line = lines[i].trim();
                    if (!line) continue;
                    const p = line.split("|");
                    if (p.length < 3) continue;
                    const label = p[2];
                    if (seenNames[label]) continue;
                    seenNames[label] = true;
                    list.push({
                        appClass: p[0],
                        execCmd: p[1],
                        title: label,
                        iconPath: p[3] || ""
                    });
                }
                if (list.length > 0)
                    root.pinnedApps = list;
            }
        }
        Component.onCompleted: running = true
    }

    // Discover installed .desktop applications for the Caelestia-style Launcher
    Process {
        id: installedAppsProc
        command: [
            "sh", "-c",
            "for f in /usr/share/applications/*.desktop /usr/local/share/applications/*.desktop /var/lib/flatpak/exports/share/applications/*.desktop \"$HOME/.local/share/applications\"/*.desktop \"$HOME/.local/share/flatpak/exports/share/applications\"/*.desktop; do " +
            "  [ -f \"$f\" ] || continue; " +
            "  grep -q '^NoDisplay=true' \"$f\" && continue; " +
            "  name=$(awk -F= '/^Name=/{print $2; exit}' \"$f\"); " +
            "  desc=$(awk -F= '/^(GenericName|Comment)=/{print $2; exit}' \"$f\"); " +
            "  execCmd=$(awk -F= '/^Exec=/{print $2; exit}' \"$f\" | sed 's/ %[a-zA-Z]//g'); " +
            "  iconName=$(awk -F= '/^Icon=/{print $2; exit}' \"$f\"); " +
            "  cats=$(awk -F= '/^Categories=/{print $2; exit}' \"$f\"); " +
            "  iconPath=''; " +
            "  if [ -n \"$iconName\" ]; then " +
            "    if [ -f \"$iconName\" ]; then iconPath=\"$iconName\"; " +
            "    else " +
            "      for dir in /usr/share/icons/hicolor/256x256/apps /usr/share/icons/hicolor/128x128/apps /usr/share/icons/hicolor/64x64/apps /usr/share/icons/hicolor/48x48/apps /usr/share/icons/hicolor/scalable/apps /usr/share/icons/Adwaita/scalable/apps /usr/share/icons/Adwaita/48x48/apps /usr/share/pixmaps \"$HOME/.local/share/icons/hicolor/128x128/apps\" \"$HOME/.local/share/icons/hicolor/scalable/apps\"; do " +
            "        for ext in png svg; do " +
            "          if [ -f \"$dir/$iconName.$ext\" ]; then iconPath=\"$dir/$iconName.$ext\"; break 2; fi; " +
            "        done; " +
            "      done; " +
            "    fi; " +
            "  fi; " +
            "  [ -n \"$name\" ] && [ -n \"$execCmd\" ] && printf '%s\\t%s\\t%s\\t%s\\t%s\\t%s\\n' \"$name\" \"$desc\" \"$execCmd\" \"$(basename \"$f\")\" \"$iconPath\" \"$cats\"; " +
            "done | sort -u -f"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n");
                const list = [];
                for (let i = 0; i < lines.length; i++) {
                    const p = lines[i].split("\t");
                    if (p.length < 4) continue;
                    list.push({ isCommand: false, name: p[0], desc: p[1] || "", execCmd: p[2], desktopFile: p[3], iconPath: p[4] || "", category: root.mapDesktopCategory(p[5] || "") });
                }
                root.installedApps = list;
            }
        }
        Component.onCompleted: running = true
    }

    function fallbackSvgForApp(appClass, title) {
        const key = (appClass + " " + title).toLowerCase();
        if (key.indexOf("console") !== -1 || key.indexOf("kgx") !== -1 || key.indexOf("term") !== -1 || key.indexOf("kitty") !== -1)
            return "M 4 17 L 10 11 L 4 5 M 12 19 L 20 19";
        if (key.indexOf("nautilus") !== -1 || key.indexOf("thunar") !== -1 || key.indexOf("files") !== -1)
            return "M 3 7 L 3 19 L 21 19 L 21 9 L 12 9 L 10 7 Z";
        if (key.indexOf("firefox") !== -1 || key.indexOf("chrom") !== -1 || key.indexOf("browser") !== -1)
            return "M 12 3 A 9 9 0 1 0 12 21 A 9 9 0 1 0 12 3 M 3 12 L 21 12 M 12 3 A 14 14 0 0 1 12 21 M 12 3 A 14 14 0 0 0 12 21";
        if (key.indexOf("calamares") !== -1)
            return "M 12 3 L 12 15 M 7 10 L 12 15 L 17 10 M 4 19 L 20 19";
        return "M 4 5 L 20 5 L 20 19 L 4 19 Z M 4 9 L 20 9";
    }

    Process {
        id: desktopLaunchProc
        property string pendingLabel: ""
        property string errBuf: ""
        stderr: StdioCollector {
            onStreamFinished: desktopLaunchProc.errBuf = text.trim()
        }
        onExited: (exitCode, exitStatus) => {
            if (exitCode !== 0) {
                root.errorModalTitle = "Failed to open " + (desktopLaunchProc.pendingLabel || "application");
                root.errorModalMessage = desktopLaunchProc.errBuf || ("Process exited with code " + exitCode + ". Check permissions or installer logs.");
                root.errorModalOpen = true;
            }
        }
    }

    function launchCalamaresInstaller(label) {
        desktopLaunchProc.pendingLabel = label || "Install Arcade OS";
        desktopLaunchProc.errBuf = "";
        desktopLaunchProc.command = [
            "sh", "-c",
            "if sudo -n --preserve-env=WAYLAND_DISPLAY,XDG_RUNTIME_DIR,QT_QPA_PLATFORM /usr/bin/calamares 2>/dev/null; then exit 0; " +
            "elif command -v pkexec >/dev/null 2>&1; then pkexec env WAYLAND_DISPLAY=\"$WAYLAND_DISPLAY\" XDG_RUNTIME_DIR=\"$XDG_RUNTIME_DIR\" QT_QPA_PLATFORM=\"$QT_QPA_PLATFORM\" /usr/bin/calamares || pkexec /usr/bin/calamares; " +
            "else sudo --preserve-env=WAYLAND_DISPLAY,XDG_RUNTIME_DIR,QT_QPA_PLATFORM /usr/bin/calamares; fi"
        ];
        desktopLaunchProc.running = true;
    }

    function openDesktopEntry(entry) {
        if (!entry || !entry.path) return;
        const p = entry.path;
        desktopLaunchProc.pendingLabel = entry.label || "Installer";
        desktopLaunchProc.errBuf = "";
        if (entry.kind === "trash" || p === "arcade://trash") {
            Quickshell.execDetached(["sh", "-c", "nautilus trash:/// >/dev/null 2>&1 || xdg-open trash:/// >/dev/null 2>&1 &"]);
            return;
        }
        if (entry.kind === "installer" || p === "arcade://installer") {
            root.launchCalamaresInstaller(entry.label || "Install Arcade OS");
        } else if (p.endsWith(".desktop")) {
            const esc = p.replace(/'/g, "'\\''");
            desktopLaunchProc.command = [
                "sh", "-c",
                "f='" + esc + "'; " +
                "execLine=$(awk -F= '/^Exec=/{sub(/^Exec=/, \"\"); print; exit}' \"$f\" 2>/dev/null | sed 's/ %[a-zA-Z]//g'); " +
                "if [ -n \"$execLine\" ]; then eval \"$execLine\"; " +
                "elif command -v gtk-launch >/dev/null 2>&1; then gtk-launch \"$(basename \"$f\")\"; " +
                "else xdg-open \"$f\"; fi"
            ];
            desktopLaunchProc.running = true;
        } else {
            Quickshell.execDetached(["sh", "-c", "xdg-open \"" + p + "\" >/dev/null 2>&1 &"]);
        }
    }

    Process {
        id: folderPreviewProc
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n");
                const items = [];
                for (let i = 0; i < lines.length; i++) {
                    const line = lines[i].trim();
                    if (!line) continue;
                    const p = line.split("\t");
                    if (p.length < 3) continue;
                    items.push({ kind: p[0], label: p[1], path: p[2], iconPath: p.length >= 4 ? p[3] : "" });
                }
                root.folderPreviewItems = items;
                root.folderPreviewOpen = true;
            }
        }
    }

    function openFolderPreview(dirPath, title, px, py) {
        if (!dirPath) return;
        root.folderPreviewPath = dirPath;
        root.folderPreviewTitle = title || dirPath.split("/").pop() || "Folder";
        root.folderPreviewX = px;
        root.folderPreviewY = py;
        const esc = dirPath.replace(/'/g, "'\\''");
        folderPreviewProc.command = [
            "sh", "-c",
            "d='" + esc + "'; [ -d \"$d\" ] || exit 0; " +
            "for f in \"$d\"/*; do " +
            "  [ -e \"$f\" ] || continue; " +
            "  b=$(basename \"$f\"); kind='file'; icon=''; " +
            "  if [ -d \"$f\" ]; then " +
            "    kind='dir'; " +
            "    if [ -f \"$f/.directory\" ]; then icon=$(awk -F= '/^Icon=/{print $2; exit}' \"$f/.directory\" 2>/dev/null); fi; " +
            "    [ -z \"$icon\" ] && icon='/usr/share/icons/ArcadeCandy/folders/blue.png'; " +
            "  fi; " +
            "  printf '%s\\t%s\\t%s\\t%s\\n' \"$kind\" \"$b\" \"$f\" \"$icon\"; " +
            "done | head -n 200"
        ];
        root.desktopMenuOpen = false;
        folderPreviewProc.running = true;
    }

    Timer {
        id: desktopRefreshDelay
        interval: 220
        onTriggered: if (!desktopEntriesProc.running) desktopEntriesProc.running = true
    }

    Process {
        id: userAvatarProc
        command: [
            "sh", "-c",
            "for p in \"$HOME/.face\" \"$HOME/.face.icon\" \"/var/lib/AccountsService/icons/$USER\"; do " +
            "  if [ -f \"$p\" ]; then echo \"$p\"; exit 0; fi; " +
            "done"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const p = text.trim();
                if (p)
                    root.userAvatarPath = p;
            }
        }
        Component.onCompleted: running = true
    }

    Process {
        id: sysInfoProc
        command: ["sh", "-c", "uname -r; awk -F: '/model name/{print $2; exit}' /proc/cpuinfo 2>/dev/null | sed 's/^ *//'"]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n");
                if (lines.length >= 1) root.systemKernel = lines[0].trim();
                if (lines.length >= 2) root.systemCpuModel = lines[1].trim();
            }
        }
        Component.onCompleted: running = true
    }

    function refreshDesktopNow() {
        if (!desktopEntriesProc.running)
            desktopEntriesProc.running = true;
    }

    function refreshDesktopDelayed() {
        desktopRefreshDelay.restart();
    }

    function scanWifi() {
        if (!wifiScanProc.running)
            wifiScanProc.running = true;
    }

    function closeAllPopups() {
        root.systemMenuOpen = false;
        root.controlMenuOpen = false;
        root.powerMenuOpen = false;
        root.statsHudOpen = false;
        root.appMenuOpen = false;
        root.spotlightOpen = false;
        root.settingsOpen = false;
        root.dockMenuOpen = false;
        root.dockSettingsOpen = false;
        root.dockPreviewOpen = false;
        root.desktopMenuOpen = false;
        root.folderPreviewOpen = false;
    }

    // --- Liquid Top-Right Notifications ---
    NotificationServer {
        keepOnReload: true
        bodySupported: true
        actionsSupported: true
        persistenceSupported: true
        onNotification: notif => {
            notif.tracked = true;
            const urg = notif.urgency !== undefined ? Number(notif.urgency) : 1;
            const ms = 1500;
            root.pushNotification(
                notif.summary || notif.appName || "Notification",
                notif.body || "",
                "",
                "",
                notif.appName || "",
                urg,
                ms
            );
        }
    }

    // Watch ~/Downloads for active downloads (.part/.crdownload/.tmp) and completed files
    property var knownDownloads: null
    property var prevDownloadBytes: ({})
    function formatBytes(b) {
        if (b >= 1073741824) return (b / 1073741824).toFixed(2) + " GB";
        if (b >= 1048576) return (b / 1048576).toFixed(1) + " MB";
        if (b >= 1024) return Math.round(b / 1024) + " KB";
        return b + " B";
    }
    Process {
        id: dlWatchProc
        command: ["sh", "-c", "for f in \"$HOME/Downloads\"/*; do [ -e \"$f\" ] || continue; b=$(basename \"$f\"); s=$(stat -c%s \"$f\" 2>/dev/null || echo 0); printf '%s\\t%s\\n' \"$b\" \"$s\"; done"]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.split("\n").map(s => s.trim()).filter(s => s.length > 0);
                const cur = {};
                const nextBytes = {};
                const active = [];
                const completedNames = [];
                for (let i = 0; i < lines.length; i++) {
                    const parts = lines[i].split("\t");
                    const name = parts[0] || "";
                    if (!name) continue;
                    const bytes = parseInt(parts[1] || "0", 10) || 0;
                    cur[name] = true;
                    const low = name.toLowerCase();
                    let clean = "";
                    if (low.endsWith(".part")) clean = name.slice(0, -5);
                    else if (low.endsWith(".crdownload")) clean = name.slice(0, -11);
                    else if (low.endsWith(".partial")) clean = name.slice(0, -8);
                    else if (low.endsWith(".tmp")) clean = name.slice(0, -4);
                    if (clean !== "") {
                        const prevB = root.prevDownloadBytes[name] || 0;
                        const diff = Math.max(0, bytes - prevB);
                        const spd = diff > 0 ? (" · " + root.formatBytes(Math.round(diff / 1.5)) + "/s") : "";
                        nextBytes[name] = bytes;
                        active.push({
                            name: name,
                            cleanName: clean,
                            bytes: bytes,
                            sizeText: root.formatBytes(bytes) + spd
                        });
                    } else {
                        completedNames.push(name);
                    }
                }
                root.prevDownloadBytes = nextBytes;
                root.activeDownloads = active;
                if (root.knownDownloads === null) {
                    root.knownDownloads = cur;
                    return;
                }
                const home = Quickshell.env("HOME") || "/tmp";
                for (let i = 0; i < completedNames.length; i++) {
                    const name = completedNames[i];
                    if (root.knownDownloads[name]) continue;
                    root.pushNotification(
                        "Download Complete",
                        name,
                        "M12 3 L12 15 M7 10 L12 15 L17 10 M4 19 L20 19",
                        home + "/Downloads/" + name,
                        "Downloads",
                        1,
                        1500
                    );
                }
                root.knownDownloads = cur;
            }
        }
    }
    Timer {
        interval: root.activeDownloads.length > 0 ? 1500 : 2500
        repeat: true
        running: true
        triggeredOnStart: true
        onTriggered: if (!dlWatchProc.running) dlWatchProc.running = true
    }

    function pushNotification(title, body, iconSvg, openPath, appName, urgency, timeoutMs) {
        const id = root.nextNotifId++;
        const urg = urgency !== undefined ? urgency : 1;
        const ttl = (timeoutMs && timeoutMs > 0) ? timeoutMs : 1500;
        const item = {
            id: id,
            title: title,
            body: body,
            iconSvg: iconSvg || "",
            openPath: openPath || "",
            appName: appName || "",
            urgency: urg
        };
        root.notifRemaining[id] = ttl;
        root.notifications = [item].concat(root.notifications).slice(0, 4);
        root.notificationHistory = [item].concat(root.notificationHistory).slice(0, 15);
    }

    function dismissNotification(id) {
        delete root.notifRemaining[id];
        root.notifications = root.notifications.filter(n => n.id !== id);
        root.notificationHistory = root.notificationHistory.filter(n => n.id !== id);
    }

    function clearAllNotifications() {
        root.notifRemaining = ({});
        root.notifications = [];
        root.notificationHistory = [];
    }

    // --- 30-Second Power Confirmation ---
    Timer {
        id: powerCountdownTimer
        interval: 1000
        repeat: true
        running: root.powerConfirmOpen
        onTriggered: {
            if (root.powerCountdown > 1) {
                root.powerCountdown -= 1;
            } else {
                root.executePowerActionNow();
            }
        }
    }

    function requestPowerAction(action) {
        root.closeAllPopups();
        root.pendingPowerAction = action;
        root.powerCountdown = 30;
        root.powerConfirmOpen = true;
    }

    function cancelPowerAction() {
        root.powerConfirmOpen = false;
        root.pendingPowerAction = "";
    }

    function executePowerActionNow() {
        const act = root.pendingPowerAction;
        root.powerConfirmOpen = false;
        root.pendingPowerAction = "";
        if (act === "poweroff") Quickshell.execDetached(["systemctl", "poweroff"]);
        else if (act === "reboot") Quickshell.execDetached(["systemctl", "reboot"]);
        else if (act === "session") Quickshell.execDetached(["sh", "-c", "loginctl terminate-session \"${XDG_SESSION_ID}\" >/dev/null 2>&1 || pkill -TERM wayfire"]);
    }

    Timer {
        interval: 100
        repeat: true
        running: root.notifications.length > 0 && !root.notifHovered
        onTriggered: {
            let expiredAny = false;
            for (let i = 0; i < root.notifications.length; i++) {
                const id = root.notifications[i].id;
                const rem = (root.notifRemaining[id] !== undefined ? root.notifRemaining[id] : 1500) - 100;
                root.notifRemaining[id] = rem;
                if (rem <= 0) expiredAny = true;
            }
            if (expiredAny) {
                root.notifications = root.notifications.filter(n => (root.notifRemaining[n.id] || 0) > 0);
            }
        }
    }

    Timer {
        id: closeStatsTimer
        interval: 260
        repeat: false
        running: false
        onTriggered: root.statsHudOpen = false
    }

    Timer {
        id: closeControlTimer
        interval: 260
        repeat: false
        running: false
        onTriggered: root.controlMenuOpen = false
    }

    function triggerLock() {
        closeAllPopups();
        Quickshell.execDetached(["sh", "-c", "qs ipc -p /etc/arcade-candy/lock/shell.qml call arcade-lock activate >/dev/null 2>&1 || ARCADE_LOCK_NOW=1 quickshell -p /etc/arcade-candy/lock/shell.qml >/dev/null 2>&1 &"]);
    }

    function resolveArcadeIcon(appId, title) {
        const themeDir = root.isDarkTheme ? "dark" : "light";
        const key = ((appId || "") + " " + (title || "")).toLowerCase();
        if (key.indexOf("calamares") !== -1) return "";
        if (key.indexOf("trash") !== -1) return "/usr/share/icons/ArcadeCandy/" + themeDir + "/trash-empty.png";
        if (key.indexOf("nautilus") !== -1 || key.indexOf("thunar") !== -1 || key.indexOf("files") !== -1) return "/usr/share/icons/ArcadeCandy/" + themeDir + "/files.png";
        if (key.indexOf("kgx") !== -1 || key.indexOf("console") !== -1 || key.indexOf("terminal") !== -1 || key.indexOf("kitty") !== -1 || key.indexOf("alacritty") !== -1) return "/usr/share/icons/ArcadeCandy/" + themeDir + "/terminal.png";
        if (key.indexOf("firefox") !== -1) return "/usr/share/icons/ArcadeCandy/" + themeDir + "/firefox.png";
        if (key.indexOf("arcade-connect") !== -1 || key === "connect") return "/usr/share/icons/ArcadeCandy/" + themeDir + "/Connect.png";
        if (key.indexOf("arcade-settings") !== -1 || key === "settings") return "/usr/share/icons/ArcadeCandy/" + themeDir + "/settings.png";
        if (key.indexOf("chromium") !== -1 || key.indexOf("chrome") !== -1) return "/usr/share/icons/ArcadeCandy/" + themeDir + "/chromium.png";
        if (key.indexOf("brave") !== -1) return "/usr/share/icons/ArcadeCandy/" + themeDir + "/brave.png";
        if (key.indexOf("browser") !== -1) return "/usr/share/icons/ArcadeCandy/" + themeDir + "/browser.png";
        if (key.indexOf("code") !== -1 || key.indexOf("vscode") !== -1) return "/usr/share/icons/ArcadeCandy/" + themeDir + "/vscode.png";
        if (key.indexOf("spotify") !== -1) return "/usr/share/icons/ArcadeCandy/" + themeDir + "/spotify.png";
        if (key.indexOf("calc") !== -1) return "/usr/share/icons/ArcadeCandy/" + themeDir + "/calculator.png";
        if (key.indexOf("settings") !== -1 || key.indexOf("control-center") !== -1) return "/usr/share/icons/ArcadeCandy/" + themeDir + "/settings.png";
        if (key.indexOf("monitor") !== -1 || key.indexOf("btop") !== -1 || key.indexOf("htop") !== -1) return "/usr/share/icons/ArcadeCandy/" + themeDir + "/monitor.png";
        if (key.indexOf("software") !== -1 || key.indexOf("store") !== -1) return "/usr/share/icons/ArcadeCandy/" + themeDir + "/store.png";
        if (key.indexOf("screenshot") !== -1) return "/usr/share/icons/ArcadeCandy/" + themeDir + "/screenshot.png";
        if (key.indexOf("camera") !== -1 || key.indexOf("snapshot") !== -1 || key.indexOf("cheese") !== -1) return "/usr/share/icons/ArcadeCandy/" + themeDir + "/camera.png";
        if (key.indexOf("vlc") !== -1 || key.indexOf("mpv") !== -1 || key.indexOf("totem") !== -1) return "/usr/share/icons/ArcadeCandy/" + themeDir + "/media.png";
        if (key.indexOf("loupe") !== -1 || key.indexOf("eog") !== -1 || key.indexOf("photos") !== -1) return "/usr/share/icons/ArcadeCandy/" + themeDir + "/photos.png";
        if (key.indexOf("password") !== -1 || key.indexOf("keyring") !== -1 || key.indexOf("seahorse") !== -1) return "/usr/share/icons/ArcadeCandy/" + themeDir + "/passwords.png";
        if (key.indexOf("task") !== -1 || key.indexOf("todo") !== -1) return "/usr/share/icons/ArcadeCandy/" + themeDir + "/tasks.png";
        return "";
    }

    function themedIconPath(p) {
        if (!p) return "";
        const themeDir = root.isDarkTheme ? "dark" : "light";
        if (p.indexOf("/ArcadeCandy/shared/trash-") !== -1) return p.replace("/ArcadeCandy/shared/", "/ArcadeCandy/" + themeDir + "/");
        if (p.indexOf("/ArcadeCandy/shared/") !== -1 || p.indexOf("/ArcadeCandy/folders/") !== -1) return p;
        return p.replace(/\/ArcadeCandy\/(dark|light)\//, "/ArcadeCandy/" + themeDir + "/").replace(/\.svg$/, ".png");
    }

    function savePinnedApps() {
        const jsonStr = JSON.stringify(root.pinnedApps || []);
        const escaped = jsonStr.replace(/'/g, "'\\''");
        Quickshell.execDetached(["sh", "-c", "mkdir -p \"$HOME/.config/arcade-candy\" && printf '%s' '" + escaped + "' > \"$HOME/.config/arcade-candy/dock-pinned.json\""]);
    }

    function movePinnedApp(idx, delta) {
        const arr = (root.pinnedApps || []).slice();
        const target = idx + delta;
        if (idx < 0 || idx >= arr.length || target < 0 || target >= arr.length) return;
        const tmp = arr[idx];
        arr[idx] = arr[target];
        arr[target] = tmp;
        root.pinnedApps = arr;
        root.savePinnedApps();
    }

    function togglePinDockItem(item) {
        if (!item) return;
        const arr = (root.pinnedApps || []).slice();
        if (item.isPinned && item.pinnedIndex >= 0 && item.pinnedIndex < arr.length) {
            arr.splice(item.pinnedIndex, 1);
        } else {
            const cls = item.appClass || "app";
            const cmd = item.execCmd || cls.toLowerCase();
            arr.push({
                appClass: cls,
                execCmd: cmd,
                title: item.title || cls,
                iconPath: item.iconPath || root.resolveArcadeIcon(cls, item.title)
            });
        }
        root.pinnedApps = arr;
        root.savePinnedApps();
    }

    function resolveDockIcon(appId, title, installed, desktopList) {
        const arcade = root.resolveArcadeIcon(appId, title);
        if (arcade) return arcade;
        const idLow = (appId || "").toLowerCase();
        const tLow = (title || "").toLowerCase();
        if (idLow.indexOf("calamares") !== -1 || tLow.indexOf("arcade installer") !== -1 || tLow.indexOf("install arcade") !== -1)
            return "/usr/share/calamares/branding/arcade/installerLogo.png";
        const apps = installed || [];
        for (let i = 0; i < apps.length; i++) {
            const a = apps[i];
            if (!a || !a.iconPath) continue;
            const df = (a.desktopFile || "").toLowerCase().replace(/\.desktop$/, "");
            const ex = (a.execCmd || "").toLowerCase();
            const nm = (a.name || "").toLowerCase();
            if ((idLow && (df === idLow || df.indexOf(idLow) !== -1 || idLow.indexOf(df) !== -1 || ex.indexOf(idLow) !== -1)) ||
                (tLow && (nm === tLow || tLow.indexOf(nm) !== -1 || nm.indexOf(tLow) !== -1))) {
                return a.iconPath;
            }
        }
        const desks = desktopList || [];
        for (let i = 0; i < desks.length; i++) {
            const d = desks[i];
            if (!d || !d.iconPath || d.iconPath.endsWith(".svg")) continue;
            const lbl = (d.label || "").toLowerCase();
            if (tLow && (lbl === tLow || tLow.indexOf(lbl) !== -1)) {
                return d.iconPath;
            }
        }
        return "";
    }

    function buildDockItems(pinned, toplevels, installed, desktopList) {
        const items = [];
        const matched = [];
        const tls = toplevels || [];

        for (let i = 0; i < pinned.length; i++) {
            const p = pinned[i];
            const group = [];
            let activeWin = null;
            for (let j = 0; j < tls.length; j++) {
                const tl = tls[j];
                if (!tl || matched.indexOf(tl) !== -1) continue;
                const appId = (tl.appId || "").toLowerCase();
                const tlTitle = (tl.title || "").toLowerCase();
                const pClass = p.appClass.toLowerCase();
                const pBin = p.execCmd.toLowerCase();
                const pTitle = p.title.toLowerCase();
                if (appId === pClass || appId.indexOf(pBin) !== -1 || (appId.length > 2 && pClass.indexOf(appId) !== -1) || (pTitle.length > 2 && tlTitle.indexOf(pTitle) !== -1)) {
                    group.push(tl);
                    matched.push(tl);
                    if (tl.activated) activeWin = tl;
                }
            }
            const rep = activeWin || (group.length > 0 ? group[0] : null);
            items.push({
                toplevel: rep,
                toplevels: group,
                appClass: rep ? (rep.appId || p.appClass) : p.appClass,
                title: p.title,
                execCmd: p.execCmd,
                iconPath: p.iconPath || root.resolveDockIcon(p.appClass, p.title, installed, desktopList),
                isPinned: true,
                pinnedIndex: i
            });
        }

        // Group remaining unpinned running windows by appId
        const unpinnedGroups = {};
        const unpinnedOrder = [];
        for (let j = 0; j < tls.length; j++) {
            const tl = tls[j];
            if (!tl || matched.indexOf(tl) !== -1) continue;
            const cls = tl.appId || "Window";
            const key = cls.toLowerCase();
            if (!unpinnedGroups[key]) {
                unpinnedGroups[key] = { cls: cls, wins: [] };
                unpinnedOrder.push(key);
            }
            unpinnedGroups[key].wins.push(tl);
        }
        for (let k = 0; k < unpinnedOrder.length; k++) {
            const g = unpinnedGroups[unpinnedOrder[k]];
            let activeWin = null;
            for (let w = 0; w < g.wins.length; w++) {
                if (g.wins[w].activated) { activeWin = g.wins[w]; break; }
            }
            const rep = activeWin || g.wins[0];
            const t = rep.title || g.cls;
            items.push({
                toplevel: rep,
                toplevels: g.wins,
                appClass: g.cls,
                title: t,
                execCmd: "",
                iconPath: root.resolveDockIcon(g.cls, t, installed, desktopList),
                isPinned: false,
                pinnedIndex: -1
            });
        }
        return items;
    }

    function launchArcadeConnect() {
        root.closeAllPopups();
        const tls = root.liveToplevels || [];
        for (let i = 0; i < tls.length; i++) {
            const id = (tls[i].appId || "").toLowerCase();
            const t = (tls[i].title || "").toLowerCase();
            if (id.indexOf("arcade-connect") !== -1 || id.indexOf("org.arcade.connect") !== -1 || t === "arcade connect") {
                tls[i].minimized = false;
                tls[i].activate();
                return;
            }
        }
        Quickshell.execDetached(["sh", "-c", "nohup arcade-connect >/dev/null 2>&1 &"]);
    }

    function handleDockClick(item) {
        if (!item) return;
        if (item.appClass === "arcade-connect" || item.execCmd === "arcade-connect") {
            root.arcadeConnectEnabled = true;
            root.launchArcadeConnect();
            return;
        }
        if (item.appClass === "arcade-settings" || item.execCmd === "arcade-settings") {
            root.toggleSettings();
            return;
        }
        const wins = item.toplevels || (item.toplevel ? [item.toplevel] : []);
        if (wins.length === 0) {
            if (item.execCmd)
                Quickshell.execDetached(["sh", "-c", "nohup " + item.execCmd + " >/dev/null 2>&1 &"]);
            return;
        }
        if (wins.length > 1) {
            let activeIdx = -1;
            for (let i = 0; i < wins.length; i++) {
                if (wins[i].activated) { activeIdx = i; break; }
            }
            const nextWin = wins[(activeIdx + 1) % wins.length];
            nextWin.minimized = false;
            nextWin.activate();
            return;
        }
        const tl = wins[0];
        if (tl.minimized) {
            tl.minimized = false;
            tl.activate();
        } else if (tl.activated) {
            tl.minimized = true;
        } else {
            tl.activate();
        }
    }

    component VectorIcon: Item {
        id: vIcon
        required property string svgPath
        property real iconSize: 18
        property color strokeColor: root.themeTextPrimary
        property color fillColor: "transparent"
        property real strokeWidth: 1.85

        width: iconSize
        height: iconSize

        Shape {
            width: 24
            height: 24
            scale: vIcon.iconSize / 24.0
            transformOrigin: Item.TopLeft
            antialiasing: true

            ShapePath {
                strokeColor: vIcon.strokeColor
                fillColor: vIcon.fillColor
                strokeWidth: vIcon.strokeWidth
                capStyle: ShapePath.RoundCap
                joinStyle: ShapePath.RoundJoin
                PathSvg { path: vIcon.svgPath }
            }
        }
    }

    // Concave corner fillet rendered as lightweight Shape (zero Canvas FBO allocation)
    component CornerFillet: Item {
        id: filletItem
        property real filletSize: 16
        property color fillColor: root.themeSurfaceSolid
        width: filletSize
        height: filletSize

        Shape {
            width: 16
            height: 16
            scale: filletItem.filletSize / 16.0
            transformOrigin: Item.TopLeft
            antialiasing: true

            ShapePath {
                strokeWidth: 0
                strokeColor: "transparent"
                fillColor: filletItem.fillColor
                PathSvg { path: "M 0 0 L 16 0 A 16 16 0 0 0 0 16 Z" }
            }
        }
    }

    // Lazy-loads popup PanelWindows on demand and unloads them after close animation completes
    component PopupLoader: Scope {
        id: selfScope
        property bool isOpen: false
        property bool keepAlive: false
        property Component popupComponent: null
        onIsOpenChanged: {
            if (isOpen) {
                unloadTimer.stop();
                keepAlive = true;
            } else {
                unloadTimer.restart();
            }
        }
        Timer {
            id: unloadTimer
            interval: 420
            repeat: false
            onTriggered: selfScope.keepAlive = false
        }
        LazyLoader {
            active: selfScope.isOpen || selfScope.keepAlive
            component: selfScope.popupComponent
        }
    }

    Variants {
        model: Quickshell.screens

        Scope {
            id: screenScope
            required property var modelData
            readonly property bool isPrimary: modelData === Quickshell.screens[0]

            // 0. Wallpaper Layer
            Wallpaper.WallpaperLayer {
                shellRoot: root
                targetScreen: screenScope.modelData
            }

            // 1. Liquid-Edge Screen Frame
            Wallpaper.ScreenFrame {
                shellRoot: root
                targetScreen: screenScope.modelData
                isPrimary: screenScope.isPrimary
            }

            // 2. Top Bar & Backdrop
            Topbar.TopBar {
                shellRoot: root
                targetScreen: screenScope.modelData
                isPrimary: screenScope.isPrimary
            }

            // 3. System Menu (lazy-loaded)
            PopupLoader {
                isOpen: screenScope.isPrimary && root.systemMenuOpen
                popupComponent: Component {
                    Topbar.SystemMenu {
                        shellRoot: root
                        targetScreen: screenScope.modelData
                        isPrimary: screenScope.isPrimary
                    }
                }
            }

            // 4. Stats & Media HUD (lazy-loaded)
            PopupLoader {
                isOpen: screenScope.isPrimary && root.statsHudOpen
                popupComponent: Component {
                    Topbar.StatsMediaHud {
                        shellRoot: root
                        targetScreen: screenScope.modelData
                        isPrimary: screenScope.isPrimary
                    }
                }
            }

            // 5. Control Center (lazy-loaded)
            PopupLoader {
                isOpen: screenScope.isPrimary && root.controlMenuOpen
                popupComponent: Component {
                    Topbar.ControlCenter {
                        shellRoot: root
                        targetScreen: screenScope.modelData
                        isPrimary: screenScope.isPrimary
                    }
                }
            }

            // 5b. Right-Edge Liquid Power Bar (lazy-loaded)
            PopupLoader {
                isOpen: screenScope.isPrimary && root.powerMenuOpen
                popupComponent: Component {
                    Topbar.PowerEdgeBar {
                        shellRoot: root
                        targetScreen: screenScope.modelData
                        isPrimary: screenScope.isPrimary
                    }
                }
            }

            // 5c. Top-Right Liquid Notification Stack (lazy-loaded)
            PopupLoader {
                isOpen: screenScope.isPrimary && !root.controlMenuOpen && !root.dndEnabled && (root.notifications.length > 0 || root.activeDownloads.length > 0)
                popupComponent: Component {
                    Topbar.NotificationCenter {
                        shellRoot: root
                        targetScreen: screenScope.modelData
                        isPrimary: screenScope.isPrimary
                    }
                }
            }

            // 5d. Power Confirmation Modal (lazy-loaded)
            LazyLoader {
                active: screenScope.isPrimary && root.powerConfirmOpen
                component: Component {
                    Modals.PowerConfirmModal {
                        shellRoot: root
                        targetScreen: screenScope.modelData
                        isPrimary: screenScope.isPrimary
                    }
                }
            }

            // 5e. Floating Volume / Brightness / Caps Lock OSD (lazy-loaded)
            PopupLoader {
                isOpen: screenScope.isPrimary && root.osdOpen
                popupComponent: Component {
                    Topbar.OsdOverlay {
                        shellRoot: root
                        targetScreen: screenScope.modelData
                        isPrimary: screenScope.isPrimary
                    }
                }
            }

            // 6. Desktop Icons Canvas
            DesktopIcons.DesktopIconsCanvas {
                shellRoot: root
                targetScreen: screenScope.modelData
                isPrimary: screenScope.isPrimary
            }

            // 7a. macOS-Style Centered Applications Menu Popup (lazy-loaded)
            PopupLoader {
                isOpen: screenScope.isPrimary && root.appMenuOpen
                popupComponent: Component {
                    Menu.ApplicationsMenu {
                        shellRoot: root
                        targetScreen: screenScope.modelData
                        isPrimary: screenScope.isPrimary
                    }
                }
            }

            // 7b. Bottom-Edge Liquid Spotlight (lazy-loaded)
            PopupLoader {
                isOpen: screenScope.isPrimary && root.spotlightOpen
                popupComponent: Component {
                    Spotlight.SpotlightLauncher {
                        shellRoot: root
                        targetScreen: screenScope.modelData
                        isPrimary: screenScope.isPrimary
                        wallpapersProc: wallpapersProc
                        addWallpaperProc: addWallpaperProc
                    }
                }
            }

            // 8. Floating Bottom Dock
            Dock.BottomDock {
                shellRoot: root
                targetScreen: screenScope.modelData
                isPrimary: screenScope.isPrimary
            }

            // 9. Dock Context Menu, Window Previews & Dock Settings (lazy-loaded)
            PopupLoader {
                isOpen: screenScope.isPrimary && (root.dockMenuOpen || root.dockSettingsOpen || root.dockPreviewOpen)
                popupComponent: Component {
                    Dock.DockPopups {
                        shellRoot: root
                        targetScreen: screenScope.modelData
                        isPrimary: screenScope.isPrimary
                    }
                }
            }

            // 10-13. Centered Modals (lazy-loaded when opened)
            LazyLoader {
                active: screenScope.isPrimary && root.errorModalOpen
                component: Component {
                    Modals.ErrorModal {
                        shellRoot: root
                        targetScreen: screenScope.modelData
                        isPrimary: screenScope.isPrimary
                    }
                }
            }

            LazyLoader {
                active: screenScope.isPrimary && root.promptModalOpen
                component: Component {
                    Modals.InputPromptModal {
                        shellRoot: root
                        targetScreen: screenScope.modelData
                        isPrimary: screenScope.isPrimary
                    }
                }
            }

            LazyLoader {
                active: screenScope.isPrimary && root.confirmModalOpen
                component: Component {
                    Modals.TrashConfirmModal {
                        shellRoot: root
                        targetScreen: screenScope.modelData
                        isPrimary: screenScope.isPrimary
                    }
                }
            }

            LazyLoader {
                active: screenScope.isPrimary && root.propsModalOpen
                component: Component {
                    Modals.PropertiesModal {
                        shellRoot: root
                        targetScreen: screenScope.modelData
                        isPrimary: screenScope.isPrimary
                    }
                }
            }
        }
    }
}
