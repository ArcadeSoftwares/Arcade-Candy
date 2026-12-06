import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import Quickshell.Wayland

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

    // Dynamic wallpaper-adaptive + custom Liquid Glass palette
    property bool isDarkTheme: true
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
    property bool dockSettingsOpen: false
    property bool dockFloating: true
    property bool dockTranslucent: true
    property bool dockShowBadge: true
    property string dockAlign: "center" // "center" | "left" | "right"
    property string dockWidthMode: "fit" // "fit" | "fill"
    property string dockVisibility: "always" // "always" | "dodge"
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
    property int brightnessPct: 100
    property bool hasBrightness: false
    property string netLabel: "Offline"
    property bool wifiUp: false
    property bool wifiEnabled: true
    property bool ethUp: false
    property bool btPowered: false
    property bool hasBluetooth: false
    property bool isLiveBoot: false
    property var wifiNetworks: []
    property var installedApps: []
    property string appSearchQuery: ""

    // Fluid popup states & startup appear animation
    property bool systemMenuOpen: false
    property bool controlMenuOpen: false
    property bool statsHudOpen: false
    property bool appMenuOpen: false
    property int launcherSelectedIndex: 0
    property string launcherCategory: "All"
    readonly property var launcherCategories: ["All", "Utilities", "Productivity", "Internet", "Creativity", "Games", "System Options", "Other"]
    property int wallpaperSelectedIndex: 0
    property var wallpapers: []
    property string activeWallpaper: "/usr/share/wallpapers/Arcade/contents/images/3840x2160.png"
    readonly property bool isWallpaperMode: root.appSearchQuery.trim().toLowerCase() === "wallpaper"
    readonly property bool isThemeMode: root.appSearchQuery.trim().toLowerCase() === "theme"
    property string themeProbeRequest: ""
    property real uiEnter: 0.0

    readonly property var launcherCommands: {
        const cmds = [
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
        root.appSearchQuery = "theme";
        root.appMenuOpen = true;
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
        if (root.dynamicTheme)
            root.updateAdaptiveTheme(root.activeWallpaper);
        else
            root.setCustomAccentHue(root.customHue);
    }

    function openWallpaperPicker() {
        root.closeAllPopups();
        root.appSearchQuery = "wallpaper";
        root.wallpaperSelectedIndex = 0;
        for (let i = 0; i < root.wallpapers.length; i++) {
            if (root.wallpapers[i].path === root.activeWallpaper) {
                root.wallpaperSelectedIndex = i;
                break;
            }
        }
        root.appMenuOpen = true;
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
        root.activeWallpaper = path;
        Quickshell.execDetached(["sh", "-c",
            "mkdir -p \"$HOME/.config/arcade-candy\" && printf '%s' \"" + path + "\" > \"$HOME/.config/arcade-candy/wallpaper\"; " +
            "(pkill -x swaybg || killall -q swaybg || kill $(pidof swaybg)) >/dev/null 2>&1 || true"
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
        if (root.launcherCategory === "System Options") return [];
        const q = root.appSearchQuery.trim().toLowerCase();
        return root.installedApps.filter(a => {
            if (root.launcherCategory !== "All" && a.category !== root.launcherCategory)
                return false;
            if (!q) return true;
            return a.name.toLowerCase().indexOf(q) !== -1 || (a.desc && a.desc.toLowerCase().indexOf(q) !== -1);
        });
    }

    readonly property var launcherCmds: {
        if (root.launcherCategory !== "All" && root.launcherCategory !== "System Options") return [];
        const q = root.appSearchQuery.trim().toLowerCase();
        if (!q) return root.launcherCommands;
        return root.launcherCommands.filter(c =>
            c.name.toLowerCase().indexOf(q) !== -1 || c.desc.toLowerCase().indexOf(q) !== -1
        );
    }

    readonly property var launcherResults: root.launcherApps.concat(root.launcherCmds)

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
        root.appMenuOpen = false;
        root.appSearchQuery = "";
        if (item.isCommand) {
            if (item.action === "lock") root.triggerLock();
            else if (item.action === "session") Quickshell.execDetached(["sh", "-c", "loginctl terminate-session \"${XDG_SESSION_ID}\" >/dev/null 2>&1 || pkill -TERM wayfire"]);
            else if (item.action === "install") Quickshell.execDetached(["sh", "-c", "sudo --preserve-env=WAYLAND_DISPLAY,XDG_RUNTIME_DIR,QT_QPA_PLATFORM /usr/bin/calamares >/dev/null 2>&1 &"]);
            else if (item.action === "reboot") Quickshell.execDetached(["systemctl", "reboot"]);
            else if (item.action === "poweroff") Quickshell.execDetached(["systemctl", "poweroff"]);
            else if (item.action === "light") root.setLightDarkMode(false);
            else if (item.action === "dark") root.setLightDarkMode(true);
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
        if (next && root.installedApps.length === 0 && !installedAppsProc.running)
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
            "echo \"ACTIVE|$cur\"; " +
            "for f in /usr/share/wallpapers/Arcade/contents/images/3840x2160.png /usr/share/wallpapers/ArcadeCandy/* \"$HOME/Pictures/Wallpapers\"/*; do " +
            "  [ -f \"$f\" ] || continue; " +
            "  case \"${f,,}\" in *.png|*.jpg|*.jpeg|*.webp) name=$(basename \"$f\" | sed 's/\\.[^.]*$//'); [ \"$name\" = \"3840x2160\" ] && name='Arcade Sunset'; printf '%s\\t%s\\n' \"$name\" \"$f\";; esac; " +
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
                        if (cur) root.activeWallpaper = cur;
                        root.updateAdaptiveTheme(root.activeWallpaper);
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
        { appClass: "org.gnome.Console", execCmd: "kgx", title: "Terminal", iconPath: "/usr/share/icons/ArcadeCandy/dark/terminal.png" },
        { appClass: "firefox", execCmd: "firefox", title: "Firefox", iconPath: "/usr/share/icons/ArcadeCandy/dark/firefox.png" },
        { appClass: "org.gnome.Nautilus", execCmd: "nautilus", title: "Files", iconPath: "/usr/share/icons/ArcadeCandy/dark/files.png" }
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
        command: ["sh", "-c", "dark=1; if command -v gsettings >/dev/null 2>&1 && gsettings get org.gnome.desktop.interface color-scheme 2>/dev/null | grep -qi 'light'; then dark=0; fi; live=0; [ -d /run/archiso ] && live=1; th=''; [ -f \"$HOME/.config/arcade-candy/theme\" ] && th=$(cat \"$HOME/.config/arcade-candy/theme\" 2>/dev/null); echo \"$dark|$live|$th\""]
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
            "wifi=0; eth=0; ssid=''; wifi_en=0; " +
            "for d in /sys/class/net/*; do " +
            "  [ -d \"$d/wireless\" ] && [ \"$(cat \"$d/operstate\" 2>/dev/null)\" = \"up\" ] && wifi=1; " +
            "  [ ! -d \"$d/wireless\" ] && [ \"$(basename \"$d\")\" != \"lo\" ] && [ \"$(cat \"$d/operstate\" 2>/dev/null)\" = \"up\" ] && eth=1; " +
            "done; " +
            "if command -v nmcli >/dev/null 2>&1; then " +
            "  [ \"$(nmcli radio wifi 2>/dev/null)\" = \"enabled\" ] && wifi_en=1; " +
            "  [ \"$wifi\" = \"1\" ] && ssid=$(nmcli -t -f ACTIVE,SSID dev wifi 2>/dev/null | awk -F: '$1==\"yes\"{print $2; exit}'); " +
            "fi; " +
            "if [ -z \"$ssid\" ] && [ \"$wifi\" = \"1\" ] && command -v iwgetid >/dev/null 2>&1; then ssid=$(iwgetid -r 2>/dev/null); fi; " +
            "has_bt=0; bt_on=0; if [ -d /sys/class/bluetooth ] && ls /sys/class/bluetooth/hci* >/dev/null 2>&1; then has_bt=1; if command -v bluetoothctl >/dev/null 2>&1 && bluetoothctl show 2>/dev/null | grep -q 'Powered: yes'; then bt_on=1; fi; fi; " +
            "echo \"${used_pct}|${mem}|${bri}|${wifi}|${eth}|${ssid}|${wifi_en}|${has_bt}|${bt_on}\""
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
            "  printf 'trash\\tTrash\\tarcade://trash\\t/usr/share/icons/ArcadeCandy/shared/trash-full.png\\n'; " +
            "else " +
            "  printf 'trash\\tTrash\\tarcade://trash\\t/usr/share/icons/ArcadeCandy/shared/trash-empty.png\\n'; " +
            "fi; " +
            "if [ \"$has_inst\" -eq 0 ] && [ -x /usr/bin/calamares ]; then " +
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
            "'org.gnome.Console|kgx|Terminal|/usr/share/icons/ArcadeCandy/dark/terminal.png' " +
            "'firefox|firefox|Firefox|/usr/share/icons/ArcadeCandy/dark/firefox.png' " +
            "'chromium|chromium|Chromium|/usr/share/icons/ArcadeCandy/dark/chromium.png' " +
            "'brave-browser|brave|Brave|/usr/share/icons/ArcadeCandy/dark/brave.png' " +
            "'org.gnome.Nautilus|nautilus|Files|/usr/share/icons/ArcadeCandy/dark/files.png' " +
            "'thunar|thunar|Files|/usr/share/icons/ArcadeCandy/dark/files.png' " +
            "'org.gnome.Settings|gnome-control-center|Settings|/usr/share/icons/ArcadeCandy/dark/settings.png'; do " +
            "  IFS='|' read -r cls bin name iconPath <<EOF\n$entry\nEOF\n" +
            "  if command -v \"$bin\" >/dev/null 2>&1; then " +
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
            "for f in /usr/share/applications/*.desktop \"$HOME/.local/share/applications\"/*.desktop; do " +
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
            "      for dir in /usr/share/icons/hicolor/128x128/apps /usr/share/icons/hicolor/64x64/apps /usr/share/icons/hicolor/48x48/apps /usr/share/icons/hicolor/scalable/apps /usr/share/icons/Adwaita/scalable/apps /usr/share/icons/Adwaita/48x48/apps /usr/share/pixmaps; do " +
            "        for ext in png svg; do " +
            "          if [ -f \"$dir/$iconName.$ext\" ]; then iconPath=\"$dir/$iconName.$ext\"; break 2; fi; " +
            "        done; " +
            "      done; " +
            "    fi; " +
            "  fi; " +
            "  [ -n \"$name\" ] && [ -n \"$execCmd\" ] && printf '%s\\t%s\\t%s\\t%s\\t%s\\t%s\\n' \"$name\" \"$desc\" \"$execCmd\" \"$(basename \"$f\")\" \"$iconPath\" \"$cats\"; " +
            "done | sort -u -f | head -n 60"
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
            desktopLaunchProc.command = [
                "sh", "-c",
                "if sudo -n --preserve-env=WAYLAND_DISPLAY,XDG_RUNTIME_DIR,QT_QPA_PLATFORM /usr/bin/calamares 2>/dev/null; then exit 0; " +
                "elif command -v pkexec >/dev/null 2>&1; then pkexec env WAYLAND_DISPLAY=\"$WAYLAND_DISPLAY\" XDG_RUNTIME_DIR=\"$XDG_RUNTIME_DIR\" QT_QPA_PLATFORM=\"$QT_QPA_PLATFORM\" /usr/bin/calamares || pkexec /usr/bin/calamares; " +
                "else sudo --preserve-env=WAYLAND_DISPLAY,XDG_RUNTIME_DIR,QT_QPA_PLATFORM /usr/bin/calamares; fi"
            ];
            desktopLaunchProc.running = true;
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

    function closeAllPopups() {
        root.systemMenuOpen = false;
        root.controlMenuOpen = false;
        root.statsHudOpen = false;
        root.appMenuOpen = false;
        root.dockMenuOpen = false;
        root.dockSettingsOpen = false;
        root.dockPreviewOpen = false;
        root.desktopMenuOpen = false;
        root.folderPreviewOpen = false;
    }

    function triggerLock() {
        closeAllPopups();
        Quickshell.execDetached(["sh", "-c", "qs ipc -p /etc/arcade-candy/lock/shell.qml call arcade-lock activate >/dev/null 2>&1 || ARCADE_LOCK_NOW=1 quickshell -p /etc/arcade-candy/lock/shell.qml >/dev/null 2>&1 &"]);
    }

    function resolveArcadeIcon(appId, title) {
        const themeDir = root.isDarkTheme ? "dark" : "light";
        const key = ((appId || "") + " " + (title || "")).toLowerCase();
        if (key.indexOf("calamares") !== -1) return "";
        if (key.indexOf("trash") !== -1) return "/usr/share/icons/ArcadeCandy/shared/trash-empty.png";
        if (key.indexOf("nautilus") !== -1 || key.indexOf("thunar") !== -1 || key.indexOf("files") !== -1) return "/usr/share/icons/ArcadeCandy/" + themeDir + "/files.png";
        if (key.indexOf("kgx") !== -1 || key.indexOf("console") !== -1 || key.indexOf("terminal") !== -1 || key.indexOf("kitty") !== -1 || key.indexOf("alacritty") !== -1) return "/usr/share/icons/ArcadeCandy/" + themeDir + "/terminal.png";
        if (key.indexOf("firefox") !== -1) return "/usr/share/icons/ArcadeCandy/" + themeDir + "/firefox.png";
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
        if (p.indexOf("/ArcadeCandy/shared/") !== -1 || p.indexOf("/ArcadeCandy/folders/") !== -1) return p;
        const themeDir = root.isDarkTheme ? "dark" : "light";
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

    function handleDockClick(item) {
        if (!item) return;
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

    Variants {
        model: Quickshell.screens

        Scope {
            id: screenScope
            required property var modelData
            readonly property bool isPrimary: modelData === Quickshell.screens[0]

            // 0. Native Circular-Reveal Desktop Wallpaper Layer (new wallpaper grows in a circle over old)
            PanelWindow {
                screen: screenScope.modelData
                color: root.themeSurfaceSolid
                WlrLayershell.layer: WlrLayer.Background
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
                exclusionMode: ExclusionMode.Ignore
                anchors { top: true; bottom: true; left: true; right: true }

                Item {
                    id: bgSwitcher
                    anchors.fill: parent
                    property real revealProgress: 0.0
                    property bool initialized: false
                    readonly property real maxRadius: Math.hypot(width, height) * 1.15

                    Connections {
                        target: root
                        function onActiveWallpaperChanged() {
                            const url = "file://" + root.activeWallpaper;
                            if (!bgSwitcher.initialized) {
                                bgBase.source = url;
                                return;
                            }
                            if (bgBase.source === url) return;
                            bgIncoming.source = url;
                            if (bgIncoming.status === Image.Ready)
                                bgSwitcher.startReveal();
                        }
                    }

                    function startReveal() {
                        revealAnim.stop();
                        revealProgress = 0.0;
                        bgRevealEffect.visible = true;
                        revealAnim.start();
                    }

                    NumberAnimation {
                        id: revealAnim
                        target: bgSwitcher
                        property: "revealProgress"
                        from: 0.02
                        to: 1.0
                        duration: 520
                        easing.type: Easing.OutCubic
                        onFinished: {
                            bgBase.source = bgIncoming.source;
                            bgRevealEffect.visible = false;
                            bgSwitcher.revealProgress = 0.0;
                            if (screenScope.isPrimary && root.dynamicTheme)
                                root.updateAdaptiveTheme(root.activeWallpaper);
                        }
                    }

                    // Existing wallpaper stays steady underneath
                    Image {
                        id: bgBase
                        anchors.fill: parent
                        source: "file://" + root.activeWallpaper
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        onStatusChanged: {
                            if (status === Image.Ready) {
                                bgSwitcher.initialized = true;
                                if (screenScope.isPrimary)
                                    Quickshell.execDetached(["sh", "-c", "(pkill -x swaybg || killall -q swaybg || kill $(pidof swaybg)) >/dev/null 2>&1 || true"]);
                            }
                        }
                    }

                    // Incoming wallpaper rendered offscreen until masked by MultiEffect
                    Image {
                        id: bgIncoming
                        anchors.fill: parent
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        visible: false
                        onStatusChanged: {
                            if (status === Image.Ready && bgSwitcher.initialized && source !== bgBase.source)
                                bgSwitcher.startReveal();
                        }
                    }

                    // Quarter-res GPU-scaled circular alpha mask (16x lighter, zero per-frame re-rasterization!)
                    Item {
                        id: revealMask
                        width: Math.max(1, Math.round(bgSwitcher.width / 4))
                        height: Math.max(1, Math.round(bgSwitcher.height / 4))
                        visible: false
                        layer.enabled: bgRevealEffect.visible
                        layer.smooth: true

                        Rectangle {
                            width: 200
                            height: 200
                            radius: 100
                            x: revealMask.width * 0.5 - 100
                            y: revealMask.height * 0.86 - 100
                            scale: (bgSwitcher.maxRadius / 400.0) * bgSwitcher.revealProgress
                            color: "#FFFFFF"
                        }
                    }

                    MultiEffect {
                        id: bgRevealEffect
                        anchors.fill: parent
                        visible: false
                        source: bgIncoming
                        maskEnabled: true
                        maskSource: revealMask
                        maskThresholdMin: 0.45
                        maskSpreadAtMin: 0.16
                    }
                }
            }

            // 1. Top Bar & Bottom Edge declared BEFORE Left/Right strips so they span full screen width (0..width) with zero side gap!
            PanelWindow {
                id: bottomBorderWindow
                visible: screenScope.isPrimary
                screen: screenScope.modelData
                color: "transparent"
                WlrLayershell.layer: WlrLayer.Top
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
                exclusionMode: ExclusionMode.Auto
                implicitHeight: 11
                anchors { bottom: true; left: true; right: true }

                Rectangle {
                    anchors { bottom: parent.bottom; left: parent.left; right: parent.right }
                    height: 8
                    color: root.themeSurfaceSolid
                }
            }
            PanelWindow {
                visible: screenScope.isPrimary
                screen: screenScope.modelData
                color: "transparent"
                WlrLayershell.layer: WlrLayer.Top
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
                exclusionMode: ExclusionMode.Auto
                implicitWidth: 11
                anchors { top: true; bottom: true; left: true }

                Rectangle {
                    anchors { top: parent.top; bottom: parent.bottom; left: parent.left }
                    width: 8
                    color: root.themeSurfaceSolid
                }
            }
            PanelWindow {
                visible: screenScope.isPrimary
                screen: screenScope.modelData
                color: "transparent"
                WlrLayershell.layer: WlrLayer.Top
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
                exclusionMode: ExclusionMode.Auto
                implicitWidth: 11
                anchors { top: true; bottom: true; right: true }

                Rectangle {
                    anchors { top: parent.top; bottom: parent.bottom; right: parent.right }
                    width: 8
                    color: root.themeSurfaceSolid
                }
            }

            // Tiny 18x18 CornerFillets at the 4 screen corners (no full-screen overlay)
            PanelWindow {
                visible: screenScope.isPrimary
                screen: screenScope.modelData
                color: "transparent"
                WlrLayershell.layer: WlrLayer.Top
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
                exclusionMode: ExclusionMode.Ignore
                mask: Region {}
                anchors { top: true; left: true }
                margins.top: 31
                margins.left: 8
                implicitWidth: 18
                implicitHeight: 18
                CornerFillet { anchors.fill: parent; filletSize: 18; rotation: 0 }
            }
            PanelWindow {
                visible: screenScope.isPrimary
                screen: screenScope.modelData
                color: "transparent"
                WlrLayershell.layer: WlrLayer.Top
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
                exclusionMode: ExclusionMode.Ignore
                mask: Region {}
                anchors { top: true; right: true }
                margins.top: 31
                margins.right: 8
                implicitWidth: 18
                implicitHeight: 18
                CornerFillet { anchors.fill: parent; filletSize: 18; rotation: 90 }
            }
            PanelWindow {
                visible: screenScope.isPrimary
                screen: screenScope.modelData
                color: "transparent"
                WlrLayershell.layer: WlrLayer.Top
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
                exclusionMode: ExclusionMode.Ignore
                mask: Region {}
                anchors { bottom: true; right: true }
                margins.bottom: 8
                margins.right: 8
                implicitWidth: 18
                implicitHeight: 18
                CornerFillet { anchors.fill: parent; filletSize: 18; rotation: 180 }
            }
            PanelWindow {
                visible: screenScope.isPrimary
                screen: screenScope.modelData
                color: "transparent"
                WlrLayershell.layer: WlrLayer.Top
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
                exclusionMode: ExclusionMode.Ignore
                mask: Region {}
                anchors { bottom: true; left: true }
                margins.bottom: 8
                margins.left: 8
                implicitWidth: 18
                implicitHeight: 18
                CornerFillet { anchors.fill: parent; filletSize: 18; rotation: 270 }
            }

            // 2. Top Bar (32px bar + 3px transparent bottom gap = 35px exclusive zone)
            PanelWindow {
                id: topBarWindow
                visible: screenScope.isPrimary
                screen: screenScope.modelData
                color: "transparent"
                WlrLayershell.layer: WlrLayer.Top
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
                exclusionMode: ExclusionMode.Auto
                implicitHeight: 35
                anchors { top: true; left: true; right: true }
                margins.left: -11
                margins.right: -11

                Rectangle {
                    anchors { top: parent.top; left: parent.left; right: parent.right }
                    height: 32
                    color: root.themeSurfaceSolid
                    border.width: 0
                    opacity: root.uiEnter
                    transform: Translate { y: (1.0 - root.uiEnter) * -32 }

                    // Visible 8x8 Canvas attached to QQuickWindow so dynamic wallpaper sampling always fires in Qt6
                    Canvas {
                        id: themeProbeCanvas
                        width: 8
                        height: 8
                        opacity: 0.001
                        property string activeUrl: ""

                        Connections {
                            target: root
                            function onThemeProbeRequestChanged() {
                                const url = root.themeProbeRequest;
                                if (!url) return;
                                if (themeProbeCanvas.activeUrl && themeProbeCanvas.activeUrl !== url)
                                    themeProbeCanvas.unloadImage(themeProbeCanvas.activeUrl);
                                themeProbeCanvas.activeUrl = url;
                                themeProbeCanvas.loadImage(url);
                            }
                        }

                        Component.onCompleted: {
                            if (root.themeProbeRequest) {
                                activeUrl = root.themeProbeRequest;
                                loadImage(activeUrl);
                            }
                        }

                        onImageLoaded: {
                            if (!activeUrl || !isImageLoaded(activeUrl) || !root.dynamicTheme) return;
                            const ctx = getContext("2d");
                            ctx.clearRect(0, 0, 8, 8);
                            ctx.drawImage(activeUrl, 0, 0, 8, 8);
                            const data = ctx.getImageData(0, 0, 8, 8).data;

                            let sumR = 0, sumG = 0, sumB = 0;
                            let bestScore = -1, bestH = 215, bestS = 0.0;
                            const count = data.length / 4;
                            for (let i = 0; i < data.length; i += 4) {
                                const r = data[i], g = data[i + 1], b = data[i + 2];
                                sumR += r; sumG += g; sumB += b;
                                const hsl = root.rgbToHsl(r, g, b);
                                const lumWeight = 1.0 - Math.abs(hsl[2] - 0.50) * 1.3;
                                const score = hsl[1] * Math.max(0.15, lumWeight);
                                if (score > bestScore) {
                                    bestScore = score;
                                    bestH = hsl[0];
                                    bestS = hsl[1];
                                }
                            }
                            const avgHsl = root.rgbToHsl(sumR / count, sumG / count, sumB / count);
                            const isMonochrome = bestS < 0.14;
                            const surfH = isMonochrome ? avgHsl[0] : bestH;
                            const surfS = isMonochrome ? 0.06 : Math.min(0.32, Math.max(0.14, avgHsl[1] * 0.45));
                            const surfL = root.isDarkTheme ? 0.095 : 0.94;
                            const accH = isMonochrome ? 215 : bestH;
                            const accS = isMonochrome ? 0.24 : Math.min(0.88, Math.max(0.55, bestS));
                            const accL = isMonochrome ? (root.isDarkTheme ? 0.72 : 0.42) : (root.isDarkTheme ? 0.60 : 0.48);

                            root.customHue = accH;
                            root.themeSurfaceSolid = root.hslToHex(surfH, surfS, surfL);
                            root.themeAccent = root.hslToHex(accH, accS, accL);
                            root.saveThemePrefs();
                            unloadImage(activeUrl);
                        }
                    }

                    // LEFT: White Arch/Arcade Logo (like macOS Apple menu) + Active App Name
                    Row {
                        anchors.left: parent.left
                        anchors.leftMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 10

                        Rectangle {
                            id: brandBtn
                            anchors.verticalCenter: parent.verticalCenter
                            height: 24
                            width: 30
                            radius: 12
                            color: root.systemMenuOpen ? root.themePillHover : (brandMouse.containsMouse ? root.themePillBg : "transparent")
                            Behavior on color { ColorAnimation { duration: 150 } }

                            Image {
                                anchors.centerIn: parent
                                width: 16
                                height: 16
                                source: "file:///usr/share/plymouth/themes/arcade/logo.png"
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                                visible: status === Image.Ready
                            }

                            Image {
                                anchors.centerIn: parent
                                width: 16
                                height: 16
                                source: "file:///usr/share/calamares/branding/arcade/arcade-logo.png"
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                                visible: status === Image.Ready && parent.children[0].status !== Image.Ready
                            }

                            MouseArea {
                                id: brandMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    const next = !root.systemMenuOpen;
                                    root.closeAllPopups();
                                    root.systemMenuOpen = next;
                                }
                            }
                        }

                        // Clean KDE-style Active Application Name (no extra menu clutter)
                        Text {
                            visible: root.activeAppName.length > 0
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.activeAppName
                            color: root.themeTextPrimary
                            font.family: root.uiFont
                            font.pixelSize: 13
                            font.weight: Font.Bold
                        }
                    }

                    // CENTER: Time (expands smoothly on hover to show full Date + Time; click toggles System/Media HUD)
                    Rectangle {
                        anchors.centerIn: parent
                        height: 26
                        width: centerClockText.implicitWidth + 20
                        radius: 13
                        color: root.statsHudOpen ? root.themePillHover : (centerClockMouse.containsMouse ? root.themePillBg : "transparent")
                        clip: true
                        Behavior on width { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                        Behavior on color { ColorAnimation { duration: 150 } }

                        Text {
                            id: centerClockText
                            anchors.centerIn: parent
                            text: centerClockMouse.containsMouse
                                ? (Qt.formatDate(clock.date, "ddd, MMM d") + "  ·  " + Qt.formatTime(clock.date, "h:mm AP"))
                                : Qt.formatTime(clock.date, "h:mm AP")
                            color: root.themeTextPrimary
                            font.family: root.uiFont
                            font.pixelSize: 12
                            font.weight: Font.Medium
                        }

                        MouseArea {
                            id: centerClockMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                const next = !root.statsHudOpen;
                                root.closeAllPopups();
                                root.statsHudOpen = next;
                            }
                        }
                    }

                    // RIGHT: Notification/Windows + Wi-Fi + Bluetooth + Battery (laptop)
                    Rectangle {
                        id: rightStatusCluster
                        anchors.right: parent.right
                        anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        height: 26
                        width: rightStatusRow.implicitWidth + 16
                        radius: 13
                        color: root.controlMenuOpen ? root.themePillHover : (rightStatusMouse.containsMouse ? root.themePillBg : "transparent")
                        Behavior on color { ColorAnimation { duration: 150 } }

                        Row {
                            id: rightStatusRow
                            anchors.centerIn: parent
                            spacing: 11

                            // Open windows / bell indicator
                            VectorIcon {
                                anchors.verticalCenter: parent.verticalCenter
                                iconSize: 14
                                strokeColor: root.liveToplevels.length > 0 ? root.themeTextPrimary : root.themeTextMuted
                                svgPath: "M18 8 A6 6 0 0 0 6 8 C6 15 3 17 3 17 L21 17 C21 17 18 15 18 8 M13.73 21 A2 2 0 0 1 10.27 21"
                            }

                            // Wi-Fi icon
                            VectorIcon {
                                anchors.verticalCenter: parent.verticalCenter
                                iconSize: 14
                                strokeColor: root.wifiUp ? root.themeTextPrimary : root.themeTextMuted
                                svgPath: root.wifiEnabled
                                    ? "M5 12.55 A11 11 0 0 1 19 12.55 M1.42 9 A16 16 0 0 1 22.58 9 M8.53 16.11 A6 6 0 0 1 15.47 16.11 M12 20 L12.01 20"
                                    : "M1 1 L23 23 M16.72 11.06 A10.94 10.94 0 0 1 19 12.55 M5 12.55 A10.94 10.94 0 0 1 10.17 10.7 M10.71 5.05 A16 16 0 0 1 22.58 9 M1.42 9 A15.91 15.91 0 0 1 6.17 6.3 M8.53 16.11 A6 6 0 0 1 15.47 16.11 M12 20 L12.01 20"
                            }

                            // Bluetooth icon
                            VectorIcon {
                                visible: root.hasBluetooth || true
                                anchors.verticalCenter: parent.verticalCenter
                                iconSize: 13
                                strokeColor: root.btPowered ? root.themeAccent : root.themeTextMuted
                                svgPath: "M6.5 6.5 L17.5 17.5 L12 23 L12 1 L17.5 6.5 L6.5 17.5"
                            }

                            // Battery (only shown on laptops)
                            Row {
                                visible: root.hasBattery
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 4

                                VectorIcon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    iconSize: 14
                                    strokeColor: root.batteryCharging ? "#4ADE80" : (root.batteryPct <= 20 ? "#F87171" : root.themeTextPrimary)
                                    svgPath: "M2 7 L18 7 L18 17 L2 17 Z M22 10 L22 14"
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: root.batteryPct + "%"
                                    color: root.themeTextPrimary
                                    font.family: root.uiFont
                                    font.pixelSize: 11
                                    font.weight: Font.Medium
                                }
                            }
                        }

                        MouseArea {
                            id: rightStatusMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                const next = !root.controlMenuOpen;
                                root.closeAllPopups();
                                root.controlMenuOpen = next;
                                if (next && !wifiScanProc.running)
                                    wifiScanProc.running = true;
                            }
                        }
                    }
                }
            }

            // 2b. Transparent Click-Catcher when any top-bar/dock popup is open (closes popups on outside click)
            PanelWindow {
                visible: screenScope.isPrimary && (root.systemMenuOpen || root.statsHudOpen || root.controlMenuOpen || root.appMenuOpen || root.dockMenuOpen || root.dockSettingsOpen)
                screen: screenScope.modelData
                color: "transparent"
                WlrLayershell.layer: WlrLayer.Top
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
                exclusionMode: ExclusionMode.Ignore
                anchors { top: true; bottom: true; left: true; right: true }

                MouseArea {
                    anchors.fill: parent
                    onPressed: root.closeAllPopups()
                }
            }

            // 3. Liquid-Edge Left System Menu (expands flush from top bar with CornerFillet)
            PanelWindow {
                visible: screenScope.isPrimary && systemMenuCard.opacity > 0.01
                screen: screenScope.modelData
                color: "transparent"
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
                exclusionMode: ExclusionMode.Ignore
                anchors { top: true; left: true }
                margins.top: 31
                margins.left: 8
                implicitWidth: 252
                implicitHeight: systemMenuCol.implicitHeight + 40

                Item {
                    id: systemMenuCard
                    anchors.fill: parent
                    opacity: root.systemMenuOpen ? 1 : 0
                    transform: Translate {
                        y: root.systemMenuOpen ? 0 : -20
                        Behavior on y { NumberAnimation { duration: 200; easing.type: Easing.InOutCubic } }
                    }
                    Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.InOutCubic } }

                    // Concave liquid fillets merging menu into top bar and 8px left border
                    CornerFillet {
                        anchors.top: parent.top
                        anchors.left: menuBody.right
                        filletSize: 18
                        rotation: 0
                    }
                    CornerFillet {
                        anchors.top: menuBody.bottom
                        anchors.left: menuBody.left
                        filletSize: 18
                        rotation: 0
                    }

                    Rectangle {
                        id: menuBody
                        anchors.top: parent.top
                        anchors.left: parent.left
                        width: 228
                        height: systemMenuCol.implicitHeight + 24
                        radius: 18
                        color: root.themeSurfaceSolid

                        // Flatten top & left edges so it merges seamlessly into top bar & left border
                        Rectangle {
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.right: parent.right
                            height: 18
                            color: root.themeSurfaceSolid
                        }
                        Rectangle {
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            anchors.left: parent.left
                            width: 18
                            color: root.themeSurfaceSolid
                        }

                        Column {
                            id: systemMenuCol
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: 10
                            spacing: 4

                            Repeater {
                                model: {
                                    const items = [
                                        { label: "Lock Screen", svg: "M 6 11 L 18 11 L 18 20 L 6 20 Z M 8 11 L 8 7 A 4 4 0 0 1 16 7 L 16 11", action: "lock", danger: false },
                                        { label: "Change Session", svg: "M9 21 L5 21 A2 2 0 0 1 3 19 L3 5 A2 2 0 0 1 5 3 L9 3 M16 17 L21 12 L16 7 M21 12 L9 12", action: "session", danger: false }
                                    ];
                                    if (root.isLiveBoot)
                                        items.push({ label: "Install Arcade OS", svg: "M12 3 L12 15 M7 10 L12 15 L17 10 M4 19 L20 19", action: "install", danger: false });
                                    items.push({ label: "Restart", svg: "M23 4 L23 10 L17 10 M20.49 15 A9 9 0 1 1 18.37 5.64 L23 10", action: "reboot", danger: false });
                                    items.push({ label: "Shut Down", svg: "M18.36 6.64 A9 9 0 1 1 5.64 6.64 M12 2 L12 12", action: "poweroff", danger: true });
                                    return items;
                                }

                                delegate: Rectangle {
                                    required property var modelData
                                    width: systemMenuCol.width
                                    height: 34
                                    radius: 10
                                    color: sysItemM.containsMouse ? (modelData.danger ? "#4D991B1B" : root.themePillHover) : "transparent"

                                    Row {
                                        anchors.verticalCenter: parent.verticalCenter
                                        anchors.left: parent.left
                                        anchors.leftMargin: 10
                                        spacing: 10

                                        VectorIcon {
                                            anchors.verticalCenter: parent.verticalCenter
                                            iconSize: 15
                                            strokeColor: modelData.danger && sysItemM.containsMouse ? "#FCA5A5" : root.themeTextPrimary
                                            svgPath: modelData.svg
                                        }

                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: modelData.label
                                            color: modelData.danger && sysItemM.containsMouse ? "#FCA5A5" : root.themeTextPrimary
                                            font.family: root.uiFont
                                            font.pixelSize: 12
                                            font.weight: Font.Medium
                                        }
                                    }

                                    MouseArea {
                                        id: sysItemM
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (modelData.action === "wallpaper") {
                                                root.openWallpaperPicker();
                                                return;
                                            }
                                            if (modelData.action === "theme") {
                                                root.openThemePicker();
                                                return;
                                            }
                                            root.closeAllPopups();
                                            if (modelData.action === "lock")
                                                root.triggerLock();
                                            else if (modelData.action === "session")
                                                Quickshell.execDetached(["sh", "-c", "loginctl terminate-session \"${XDG_SESSION_ID}\" >/dev/null 2>&1 || pkill -TERM wayfire"]);
                                            else if (modelData.action === "install")
                                                Quickshell.execDetached(["sh", "-c", "sudo --preserve-env=WAYLAND_DISPLAY,XDG_RUNTIME_DIR,QT_QPA_PLATFORM /usr/bin/calamares >/dev/null 2>&1 &"]);
                                            else if (modelData.action === "reboot")
                                                Quickshell.execDetached(["systemctl", "reboot"]);
                                            else if (modelData.action === "poweroff")
                                                Quickshell.execDetached(["systemctl", "poweroff"]);
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // 4. Liquid-Edge Center Performance & Media HUD (expands flush from top bar with circular gauges like Image 3)
            PanelWindow {
                visible: screenScope.isPrimary && statsHudCard.opacity > 0.01
                screen: screenScope.modelData
                color: "transparent"
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
                exclusionMode: ExclusionMode.Ignore
                anchors { top: true }
                margins.top: 31
                implicitWidth: 460
                implicitHeight: 156

                Item {
                    id: statsHudCard
                    anchors.fill: parent
                    opacity: root.statsHudOpen ? 1 : 0
                    transform: Translate {
                        y: root.statsHudOpen ? 0 : -20
                        Behavior on y { NumberAnimation { duration: 200; easing.type: Easing.InOutCubic } }
                    }
                    Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.InOutCubic } }

                    CornerFillet { anchors.top: parent.top; anchors.right: statsBody.left; filletSize: 16; rotation: 90 }
                    CornerFillet { anchors.top: parent.top; anchors.left: statsBody.right; filletSize: 16; rotation: 0 }

                    Rectangle {
                        id: statsBody
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 420
                        radius: 22
                        color: root.themeSurfaceSolid

                        Rectangle {
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.right: parent.right
                            height: 22
                            color: root.themeSurfaceSolid
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 18
                            spacing: 16

                            // CPU Circular Gauge
                            Item {
                                Layout.preferredWidth: 88
                                Layout.preferredHeight: 88
                                Canvas {
                                    anchors.fill: parent
                                    property real pct: (parseInt(root.cpuText, 10) || 0) / 100.0
                                    onPctChanged: requestPaint()
                                    onPaint: {
                                        var ctx = getContext("2d");
                                        ctx.clearRect(0, 0, width, height);
                                        var cx = width / 2, cy = height / 2, r = width / 2 - 7;
                                        ctx.lineWidth = 6;
                                        ctx.lineCap = "round";
                                        ctx.strokeStyle = "#24FFFFFF";
                                        ctx.beginPath(); ctx.arc(cx, cy, r, 0.75 * Math.PI, 2.25 * Math.PI); ctx.stroke();
                                        ctx.strokeStyle = root.themeAccent;
                                        ctx.beginPath(); ctx.arc(cx, cy, r, 0.75 * Math.PI, (0.75 + 1.5 * Math.max(0.03, Math.min(1, pct))) * Math.PI); ctx.stroke();
                                    }
                                }
                                Column {
                                    anchors.centerIn: parent
                                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.cpuText; color: root.themeTextPrimary; font.family: root.uiFont; font.pixelSize: 16; font.weight: Font.Bold }
                                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: "CPU"; color: root.themeTextMuted; font.family: root.uiFont; font.pixelSize: 10 }
                                }
                            }

                            // RAM Circular Gauge
                            Item {
                                Layout.preferredWidth: 88
                                Layout.preferredHeight: 88
                                Canvas {
                                    anchors.fill: parent
                                    property real pct: (parseInt(root.ramText, 10) || 0) / 100.0
                                    onPctChanged: requestPaint()
                                    onPaint: {
                                        var ctx = getContext("2d");
                                        ctx.clearRect(0, 0, width, height);
                                        var cx = width / 2, cy = height / 2, r = width / 2 - 7;
                                        ctx.lineWidth = 6;
                                        ctx.lineCap = "round";
                                        ctx.strokeStyle = "#24FFFFFF";
                                        ctx.beginPath(); ctx.arc(cx, cy, r, 0.75 * Math.PI, 2.25 * Math.PI); ctx.stroke();
                                        ctx.strokeStyle = "#C084FC";
                                        ctx.beginPath(); ctx.arc(cx, cy, r, 0.75 * Math.PI, (0.75 + 1.5 * Math.max(0.03, Math.min(1, pct))) * Math.PI); ctx.stroke();
                                    }
                                }
                                Column {
                                    anchors.centerIn: parent
                                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.ramText; color: root.themeTextPrimary; font.family: root.uiFont; font.pixelSize: 16; font.weight: Font.Bold }
                                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: "RAM"; color: root.themeTextMuted; font.family: root.uiFont; font.pixelSize: 10 }
                                }
                            }

                            Rectangle { width: 1; Layout.fillHeight: true; color: root.themeRim }

                            // Media Info + Controls
                            Column {
                                Layout.fillWidth: true
                                Layout.alignment: Qt.AlignVCenter
                                spacing: 6
                                Text {
                                    width: parent.width
                                    elide: Text.ElideRight
                                    text: root.activePlayer ? (root.activePlayer.trackTitle || "Playing Media") : "No Media Playing"
                                    color: root.themeTextPrimary
                                    font.family: root.uiFont
                                    font.pixelSize: 12
                                    font.weight: Font.SemiBold
                                }
                                Text {
                                    width: parent.width
                                    elide: Text.ElideRight
                                    text: root.activePlayer ? (root.activePlayer.trackArtist || "Media Player") : "Arcade Candy"
                                    color: root.themeTextMuted
                                    font.family: root.uiFont
                                    font.pixelSize: 11
                                }
                                Row {
                                    visible: Boolean(root.activePlayer)
                                    spacing: 10
                                    MouseArea {
                                        width: 24; height: 24; cursorShape: Qt.PointingHandCursor
                                        onClicked: if (root.activePlayer) root.activePlayer.previous()
                                        VectorIcon { anchors.centerIn: parent; iconSize: 14; svgPath: "M19 20 L9 12 L19 4 Z M5 19 L5 5" }
                                    }
                                    MouseArea {
                                        width: 26; height: 26; cursorShape: Qt.PointingHandCursor
                                        onClicked: if (root.activePlayer) root.activePlayer.togglePlaying()
                                        VectorIcon { anchors.centerIn: parent; iconSize: 15; svgPath: (root.activePlayer && root.activePlayer.isPlaying) ? "M6 4 L10 4 L10 20 L6 20 Z M14 4 L18 4 L18 20 L14 20 Z" : "M5 3 L19 12 L5 21 Z" }
                                    }
                                    MouseArea {
                                        width: 24; height: 24; cursorShape: Qt.PointingHandCursor
                                        onClicked: if (root.activePlayer) root.activePlayer.next()
                                        VectorIcon { anchors.centerIn: parent; iconSize: 14; svgPath: "M5 4 L15 12 L5 20 Z M19 5 L19 19" }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // 5. Fluid Right Wi-Fi / Bluetooth / Volume / Brightness Control Center
            PanelWindow {
                visible: screenScope.isPrimary && controlCard.opacity > 0.01
                screen: screenScope.modelData
                color: "transparent"
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
                exclusionMode: ExclusionMode.Ignore
                anchors { top: true; right: true }
                margins.top: 31
                margins.right: 8
                implicitWidth: 324
                implicitHeight: controlCol.implicitHeight + 44

                Item {
                    id: controlCard
                    anchors.fill: parent
                    opacity: root.controlMenuOpen ? 1 : 0
                    transform: Translate {
                        y: root.controlMenuOpen ? 0 : -20
                        Behavior on y { NumberAnimation { duration: 200; easing.type: Easing.InOutCubic } }
                    }
                    Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.InOutCubic } }

                    // Concave liquid fillets merging control center into top bar and 8px right border
                    CornerFillet {
                        anchors.top: parent.top
                        anchors.right: controlBody.left
                        filletSize: 18
                        rotation: 90
                    }
                    CornerFillet {
                        anchors.top: controlBody.bottom
                        anchors.right: controlBody.right
                        filletSize: 18
                        rotation: 90
                    }

                    Rectangle {
                        id: controlBody
                        anchors.top: parent.top
                        anchors.right: parent.right
                        width: 300
                        height: controlCol.implicitHeight + 28
                        radius: 20
                        color: root.themeSurfaceSolid

                        Rectangle {
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.right: parent.right
                            height: 20
                            color: root.themeSurfaceSolid
                        }
                        Rectangle {
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            anchors.right: parent.right
                            width: 20
                            color: root.themeSurfaceSolid
                        }

                    Column {
                        id: controlCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 14
                        spacing: 12

                        // Quick Toggles: Wi-Fi + Bluetooth
                        Row {
                            width: parent.width
                            spacing: 10

                            // Wi-Fi Tile
                            Rectangle {
                                width: (parent.width - 10) / 2
                                height: 54
                                radius: 13
                                color: root.wifiEnabled ? root.themeAccentSoft : root.themePillBg
                                border.width: 1
                                border.color: root.wifiEnabled ? root.themeAccent : root.themeRim

                                Row {
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.left: parent.left
                                    anchors.leftMargin: 10
                                    spacing: 8

                                    VectorIcon {
                                        anchors.verticalCenter: parent.verticalCenter
                                        iconSize: 16
                                        strokeColor: root.wifiEnabled ? root.themeAccent : root.themeTextMuted
                                        svgPath: "M5 12.55 A11 11 0 0 1 19 12.55 M1.42 9 A16 16 0 0 1 22.58 9 M8.53 16.11 A6 6 0 0 1 15.47 16.11 M12 20 L12.01 20"
                                    }
                                    Column {
                                        anchors.verticalCenter: parent.verticalCenter
                                        Text { text: "Wi-Fi"; color: root.themeTextPrimary; font.family: root.uiFont; font.pixelSize: 12; font.weight: Font.SemiBold }
                                        Text { width: 82; elide: Text.ElideRight; text: root.netLabel; color: root.themeTextMuted; font.family: root.uiFont; font.pixelSize: 10 }
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        const next = root.wifiEnabled ? "off" : "on";
                                        Quickshell.execDetached(["sh", "-c", "nmcli radio wifi " + next]);
                                        root.wifiEnabled = !root.wifiEnabled;
                                    }
                                }
                            }

                            // Bluetooth Tile
                            Rectangle {
                                width: (parent.width - 10) / 2
                                height: 54
                                radius: 13
                                color: root.btPowered ? root.themeAccentSoft : root.themePillBg
                                border.width: 1
                                border.color: root.btPowered ? root.themeAccent : root.themeRim

                                Row {
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.left: parent.left
                                    anchors.leftMargin: 10
                                    spacing: 8

                                    VectorIcon {
                                        anchors.verticalCenter: parent.verticalCenter
                                        iconSize: 16
                                        strokeColor: root.btPowered ? root.themeAccent : root.themeTextMuted
                                        svgPath: "M6.5 6.5 L17.5 17.5 L12 23 L12 1 L17.5 6.5 L6.5 17.5"
                                    }
                                    Column {
                                        anchors.verticalCenter: parent.verticalCenter
                                        Text { text: "Bluetooth"; color: root.themeTextPrimary; font.family: root.uiFont; font.pixelSize: 12; font.weight: Font.SemiBold }
                                        Text { text: root.btPowered ? "On" : "Off"; color: root.themeTextMuted; font.family: root.uiFont; font.pixelSize: 10 }
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        const next = root.btPowered ? "off" : "on";
                                        Quickshell.execDetached(["sh", "-c", "bluetoothctl power " + next]);
                                        root.btPowered = !root.btPowered;
                                    }
                                }
                            }
                        }

                        // Nearby Wi-Fi Networks
                        Column {
                            visible: root.wifiEnabled && root.wifiNetworks.length > 0
                            width: parent.width
                            spacing: 4

                            Text {
                                text: "WI-FI NETWORKS"
                                color: root.themeTextMuted
                                font.family: root.uiFont
                                font.pixelSize: 10
                                font.weight: Font.SemiBold
                            }

                            Repeater {
                                model: root.wifiNetworks
                                delegate: Rectangle {
                                    required property var modelData
                                    width: controlCol.width
                                    height: 30
                                    radius: 8
                                    color: wifiItemM.containsMouse ? root.themePillHover : (modelData.active ? root.themePillBg : "transparent")

                                    Row {
                                        anchors.verticalCenter: parent.verticalCenter
                                        anchors.left: parent.left
                                        anchors.leftMargin: 8
                                        spacing: 8

                                        VectorIcon {
                                            anchors.verticalCenter: parent.verticalCenter
                                            iconSize: 13
                                            strokeColor: modelData.active ? root.themeAccent : root.themeTextMuted
                                            svgPath: "M5 12.55 A11 11 0 0 1 19 12.55 M8.53 16.11 A6 6 0 0 1 15.47 16.11 M12 20 L12.01 20"
                                        }
                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: controlCol.width - 70
                                            elide: Text.ElideRight
                                            text: modelData.ssid
                                            color: root.themeTextPrimary
                                            font.family: root.uiFont
                                            font.pixelSize: 11
                                            font.weight: modelData.active ? Font.SemiBold : Font.Normal
                                        }
                                    }

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        anchors.right: parent.right
                                        anchors.rightMargin: 8
                                        text: modelData.signal + "%"
                                        color: root.themeTextMuted
                                        font.family: root.uiFont
                                        font.pixelSize: 10
                                    }

                                    MouseArea {
                                        id: wifiItemM
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: Quickshell.execDetached(["nmcli", "dev", "wifi", "connect", modelData.ssid])
                                    }
                                }
                            }
                        }

                        // Vertical Pill Sliders (Sound + Brightness, matching Image 3)
                        Row {
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: 28

                            // Vertical Sound Slider
                            Column {
                                spacing: 6
                                Item {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: 30
                                    height: 112

                                    readonly property real ratio: Math.max(0, Math.min(1, root.volPct / 100))

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: 15
                                        color: root.themePillBg

                                        Rectangle {
                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            anchors.bottom: parent.bottom
                                            height: Math.max(30, parent.height * parent.parent.ratio)
                                            radius: 15
                                            color: root.volMuted ? root.themeTextMuted : root.themeAccent
                                        }
                                    }

                                    Rectangle {
                                        width: 30
                                        height: 30
                                        radius: 15
                                        color: root.themeSurfaceSolid
                                        border.width: 1
                                        border.color: root.themeRim
                                        y: Math.max(0, Math.min(parent.height - height, (parent.height - height) * (1 - parent.ratio)))

                                        VectorIcon {
                                            anchors.centerIn: parent
                                            iconSize: 14
                                            strokeColor: root.themeTextPrimary
                                            svgPath: root.volMuted
                                                ? "M11 5 L6 9 L2 9 L2 15 L6 15 L11 19 Z M23 9 L17 15 M17 9 L23 15"
                                                : "M11 5 L6 9 L2 9 L2 15 L6 15 L11 19 Z M15.54 8.46 A5 5 0 0 1 15.54 15.54"
                                        }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: mouse => {
                                            if (root.audioSink && root.audioSink.audio) {
                                                root.audioSink.audio.muted = false;
                                                root.audioSink.audio.volume = Math.max(0, Math.min(1, 1 - (mouse.y / height)));
                                            }
                                        }
                                        onPositionChanged: mouse => {
                                            if (pressed && root.audioSink && root.audioSink.audio) {
                                                root.audioSink.audio.muted = false;
                                                root.audioSink.audio.volume = Math.max(0, Math.min(1, 1 - (mouse.y / height)));
                                            }
                                        }
                                    }
                                }

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: root.volMuted ? "Muted" : ("Sound " + root.volPct + "%")
                                    color: root.themeTextMuted
                                    font.family: root.uiFont
                                    font.pixelSize: 10
                                    font.weight: Font.Medium
                                }
                            }

                            // Vertical Brightness Slider (when supported)
                            Column {
                                visible: root.hasBrightness
                                spacing: 6
                                Item {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: 30
                                    height: 112

                                    readonly property real ratio: Math.max(0, Math.min(1, root.brightnessPct / 100))

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: 15
                                        color: root.themePillBg

                                        Rectangle {
                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            anchors.bottom: parent.bottom
                                            height: Math.max(30, parent.height * parent.parent.ratio)
                                            radius: 15
                                            color: root.themeAccent
                                        }
                                    }

                                    Rectangle {
                                        width: 30
                                        height: 30
                                        radius: 15
                                        color: root.themeSurfaceSolid
                                        border.width: 1
                                        border.color: root.themeRim
                                        y: Math.max(0, Math.min(parent.height - height, (parent.height - height) * (1 - parent.ratio)))

                                        VectorIcon {
                                            anchors.centerIn: parent
                                            iconSize: 14
                                            strokeColor: root.themeTextPrimary
                                            svgPath: "M12 7 A5 5 0 1 0 12 17 A5 5 0 1 0 12 7 M12 2 L12 4 M12 20 L12 22 M4.93 4.93 L6.34 6.34 M17.66 17.66 L19.07 19.07 M2 12 L4 12 M20 12 L22 12 M4.93 19.07 L6.34 17.66 M17.66 6.34 L19.07 4.93"
                                        }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: mouse => {
                                            const pct = Math.max(5, Math.min(100, Math.round((1 - (mouse.y / height)) * 100)));
                                            root.brightnessPct = pct;
                                            Quickshell.execDetached(["brightnessctl", "set", pct + "%"]);
                                        }
                                        onPositionChanged: mouse => {
                                            if (pressed) {
                                                const pct = Math.max(5, Math.min(100, Math.round((1 - (mouse.y / height)) * 100)));
                                                root.brightnessPct = pct;
                                                Quickshell.execDetached(["brightnessctl", "set", pct + "%"]);
                                            }
                                        }
                                    }
                                }

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: "Bright " + root.brightnessPct + "%"
                                    color: root.themeTextMuted
                                    font.family: root.uiFont
                                    font.pixelSize: 10
                                    font.weight: Font.Medium
                                }
                            }
                        }
                    }
                    }
                }
            }

            // 6. Desktop Icons Canvas (~/Desktop — free drag placement, resizable, Delete key)
            PanelWindow {
                id: desktopPanel
                visible: screenScope.isPrimary && (root.desktopEntries.length > 0 || root.desktopMenuOpen)
                screen: screenScope.modelData
                color: "transparent"
                WlrLayershell.layer: WlrLayer.Bottom
                WlrLayershell.keyboardFocus: (root.selectedDesktopPath !== "" && !root.appMenuOpen && !root.promptModalOpen && !root.confirmModalOpen && !root.errorModalOpen) ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
                exclusionMode: ExclusionMode.Ignore
                anchors { top: true; bottom: true; left: true; right: true }
                margins.top: 54
                margins.bottom: 96
                margins.left: 24
                margins.right: 24

                Item {
                    id: desktopCanvas
                    anchors.fill: parent
                    focus: root.selectedDesktopPath !== ""
                    readonly property var layoutMap: root.computeDesktopLayout(root.desktopEntries, root.desktopPositions, width, height, root.desktopIconSize, root.desktopArrange)

                    Keys.onPressed: event => {
                        if (event.key === Qt.Key_Delete || event.key === Qt.Key_Backspace) {
                            const targets = (root.selectedDesktopPaths || []).filter(p => p && p !== "arcade://installer" && p !== "arcade://trash");
                            if (targets.length === 0 && root.selectedDesktopPath && root.selectedDesktopPath !== "arcade://installer" && root.selectedDesktopPath !== "arcade://trash")
                                targets.push(root.selectedDesktopPath);
                            if (targets.length > 0) {
                                root.confirmModalTargets = targets;
                                root.confirmModalTargetPath = targets[0];
                                if (targets.length === 1) {
                                    const nm = targets[0].split("/").pop() || "item";
                                    root.confirmModalTitle = "Move to Trash?";
                                    root.confirmModalMessage = "Are you sure you want to move \"" + nm + "\" to the Trash?";
                                } else {
                                    root.confirmModalTitle = "Move " + targets.length + " Items to Trash?";
                                    root.confirmModalMessage = "Are you sure you want to move these " + targets.length + " selected items to the Trash?";
                                }
                                root.confirmModalOpen = true;
                                event.accepted = true;
                            }
                        }
                    }

                    MouseArea {
                        id: desktopBgMouse
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        property real selStartX: 0
                        property real selStartY: 0
                        property bool selActive: false
                        property real selX: 0
                        property real selY: 0
                        property real selW: 0
                        property real selH: 0

                        onPressed: mouse => {
                            selStartX = mouse.x;
                            selStartY = mouse.y;
                            selActive = false;
                            selX = mouse.x; selY = mouse.y; selW = 0; selH = 0;
                            root.closeAllPopups();
                        }

                        onPositionChanged: mouse => {
                            if (!(mouse.buttons & (Qt.LeftButton | Qt.RightButton))) return;
                            if (!selActive && (Math.abs(mouse.x - selStartX) > 6 || Math.abs(mouse.y - selStartY) > 6))
                                selActive = true;
                            if (!selActive) return;
                            selX = Math.min(selStartX, mouse.x);
                            selY = Math.min(selStartY, mouse.y);
                            selW = Math.abs(mouse.x - selStartX);
                            selH = Math.abs(mouse.y - selStartY);

                            const hits = [];
                            const cellW = root.desktopIconSize + 44;
                            const cellH = root.desktopIconSize + 48;
                            const lmap = desktopCanvas.layoutMap;
                            for (let i = 0; i < root.desktopEntries.length; i++) {
                                const p = root.desktopEntries[i].path;
                                const pos = lmap[p];
                                if (!pos) continue;
                                if (pos.x < selX + selW && pos.x + cellW > selX && pos.y < selY + selH && pos.y + cellH > selY)
                                    hits.push(p);
                            }
                            root.selectedDesktopPaths = hits;
                            root.selectedDesktopPath = hits.length > 0 ? hits[0] : "";
                            if (hits.length > 0) desktopCanvas.forceActiveFocus();
                        }

                        onReleased: mouse => {
                            if (selActive) {
                                selActive = false;
                                selW = 0; selH = 0;
                                return;
                            }
                            root.selectedDesktopPath = "";
                            root.selectedDesktopPaths = [];
                            if (mouse.button === Qt.RightButton) {
                                root.desktopMenuEntry = null;
                                root.desktopMenuX = mouse.x;
                                root.desktopMenuY = mouse.y;
                                root.desktopMenuOpen = true;
                            }
                        }
                    }

                    // Translucent Marquee Selection Box
                    Rectangle {
                        visible: desktopBgMouse.selActive && desktopBgMouse.selW > 2 && desktopBgMouse.selH > 2
                        x: desktopBgMouse.selX
                        y: desktopBgMouse.selY
                        width: desktopBgMouse.selW
                        height: desktopBgMouse.selH
                        radius: 6
                        color: Qt.rgba(root.themeAccent.r, root.themeAccent.g, root.themeAccent.b, 0.18)
                        border.width: 1
                        border.color: root.themeAccent
                        z: 25
                    }

                    Repeater {
                        model: root.desktopEntries

                        delegate: Rectangle {
                            id: deskDelegate
                            required property var modelData
                            required property int index
                            readonly property bool isSelected: root.selectedDesktopPath === modelData.path || (root.selectedDesktopPaths && root.selectedDesktopPaths.indexOf(modelData.path) !== -1)
                            readonly property int cellW: Math.max(98, root.desktopIconSize + 52)
                            readonly property int cellH: Math.max(102, root.desktopIconSize + 54)
                            readonly property var slotPos: desktopCanvas.layoutMap[modelData.path]
                            x: slotPos ? slotPos.x : 0
                            y: slotPos ? slotPos.y : 0
                            width: cellW
                            height: cellH
                            radius: 12
                            color: isSelected ? root.themeAccentSoft : (dIconMouse.containsMouse ? root.themePillBg : "transparent")
                            border.width: isSelected ? 1 : 0
                            border.color: root.themeAccent
                            z: dIconMouse.dragging ? 20 : 1

                            Column {
                                anchors.centerIn: parent
                                spacing: 5

                                Item {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: root.desktopIconSize
                                    height: root.desktopIconSize

                                    // Show subtle tile only for generic files without an icon image (folders & app icons sit cleanly on desktop)
                                    Rectangle {
                                        anchors.fill: parent
                                        radius: 12
                                        visible: deskImg.status !== Image.Ready && modelData.kind !== "dir"
                                        color: root.themeSurface
                                        border.width: 1
                                        border.color: root.themeRim
                                    }

                                    Image {
                                        id: deskImg
                                        anchors.fill: parent
                                        source: modelData.iconPath ? ("file://" + root.themedIconPath(modelData.iconPath)) : ""
                                        fillMode: Image.PreserveAspectFit
                                        smooth: true
                                        visible: status === Image.Ready
                                    }

                                    VectorIcon {
                                        anchors.centerIn: parent
                                        visible: deskImg.status !== Image.Ready
                                        iconSize: Math.round(root.desktopIconSize * 0.52)
                                        strokeColor: modelData.kind === "dir" ? "#60A5FA" : (modelData.kind === "app" ? "#F59E0B" : root.themeTextPrimary)
                                        svgPath: modelData.kind === "dir"
                                            ? "M 3 7 L 3 19 L 21 19 L 21 9 L 12 9 L 10 7 Z"
                                            : (modelData.kind === "app" ? "M 12 3 L 20 8 L 20 16 L 12 21 L 4 16 L 4 8 Z" : "M 6 3 L 14 3 L 19 8 L 19 21 L 6 21 Z M 14 3 L 14 8 L 19 8")
                                    }
                                }

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: deskDelegate.width - 8
                                    horizontalAlignment: Text.AlignHCenter
                                    elide: Text.ElideRight
                                    maximumLineCount: 2
                                    wrapMode: Text.WordWrap
                                    text: modelData.label
                                    color: "#FFFFFF"
                                    font.family: root.uiFont
                                    font.pixelSize: 11
                                    font.weight: Font.Medium
                                    style: Text.Raised
                                    styleColor: "#90000000"
                                }
                            }

                            MouseArea {
                                id: dIconMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                cursorShape: dragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                                property real startX: 0
                                property real startY: 0
                                property real origX: 0
                                property real origY: 0
                                property bool dragging: false
                                onPressed: mouse => {
                                    if (mouse.button === Qt.LeftButton) {
                                        startX = mouse.x;
                                        startY = mouse.y;
                                        origX = deskDelegate.x;
                                        origY = deskDelegate.y;
                                        dragging = false;
                                    }
                                }
                                onPositionChanged: mouse => {
                                    if (!(mouse.buttons & Qt.LeftButton)) return;
                                    if (!dragging && (Math.abs(mouse.x - startX) > 6 || Math.abs(mouse.y - startY) > 6))
                                        dragging = true;
                                    if (!dragging) return;
                                    const pt = dIconMouse.mapToItem(desktopCanvas, mouse.x, mouse.y);
                                    const nx = Math.max(0, Math.min(desktopCanvas.width - deskDelegate.width, pt.x - startX));
                                    const ny = Math.max(0, Math.min(desktopCanvas.height - deskDelegate.height, pt.y - startY));
                                    deskDelegate.x = nx;
                                    deskDelegate.y = ny;
                                }
                                onReleased: mouse => {
                                    if (dragging) {
                                        dragging = false;
                                        const trashPos = desktopCanvas.layoutMap["arcade://trash"];
                                        if (modelData.path !== "arcade://trash" && modelData.path !== "arcade://installer" && trashPos) {
                                            const cx = deskDelegate.x + deskDelegate.width * 0.5;
                                            const cy = deskDelegate.y + deskDelegate.height * 0.5;
                                            if (cx >= trashPos.x - 10 && cx <= trashPos.x + deskDelegate.width + 10 &&
                                                cy >= trashPos.y - 10 && cy <= trashPos.y + deskDelegate.height + 10) {
                                                deskDelegate.x = origX;
                                                deskDelegate.y = origY;
                                                const sel = (root.selectedDesktopPaths || []).filter(p => p && p !== "arcade://installer" && p !== "arcade://trash");
                                                const targets = (sel.length > 1 && sel.indexOf(modelData.path) !== -1) ? sel : [modelData.path];
                                                root.confirmModalTargets = targets;
                                                root.confirmModalTargetPath = targets[0];
                                                if (targets.length === 1) {
                                                    root.confirmModalTitle = "Move to Trash?";
                                                    root.confirmModalMessage = "Are you sure you want to move \"" + modelData.label + "\" to the Trash?";
                                                } else {
                                                    root.confirmModalTitle = "Move " + targets.length + " Items to Trash?";
                                                    root.confirmModalMessage = "Are you sure you want to move these " + targets.length + " selected items to the Trash?";
                                                }
                                                root.confirmModalOpen = true;
                                                return;
                                            }
                                        }
                                        const next = Object.assign({}, root.desktopPositions || {});
                                        next[modelData.path] = { x: Math.round(deskDelegate.x), y: Math.round(deskDelegate.y) };
                                        root.desktopPositions = next;
                                        root.saveDesktopPositions();
                                    }
                                }
                                onClicked: mouse => {
                                    if (root.selectedDesktopPaths.indexOf(modelData.path) === -1) {
                                        root.selectedDesktopPaths = [modelData.path];
                                    }
                                    root.selectedDesktopPath = modelData.path;
                                    desktopCanvas.forceActiveFocus();
                                    if (mouse.button === Qt.RightButton) {
                                        root.closeAllPopups();
                                        const pt = dIconMouse.mapToItem(desktopCanvas, mouse.x, mouse.y);
                                        root.desktopMenuEntry = modelData;
                                        root.desktopMenuX = pt.x;
                                        root.desktopMenuY = pt.y;
                                        root.folderPreviewOpen = false;
                                        root.desktopMenuOpen = true;
                                    } else {
                                        root.desktopMenuOpen = false;
                                    }
                                }
                                onDoubleClicked: mouse => {
                                    if (mouse.button === Qt.LeftButton)
                                        root.openDesktopEntry(modelData);
                                }
                            }

                            // KDE-style Folder Preview Toggle Badge (▲) on top-left of folder icon
                            Rectangle {
                                visible: modelData.kind === "dir" && root.desktopShowPreviews && (dIconMouse.containsMouse || fPrevBadgeM.containsMouse || deskDelegate.isSelected)
                                anchors.top: parent.top
                                anchors.left: parent.left
                                anchors.topMargin: 2
                                anchors.leftMargin: 4
                                width: 20
                                height: 20
                                radius: 10
                                color: fPrevBadgeM.containsMouse ? root.themeAccent : "#BB18181B"
                                border.width: 1
                                border.color: "#44FFFFFF"
                                z: 15

                                VectorIcon {
                                    anchors.centerIn: parent
                                    iconSize: 10
                                    strokeColor: "#FFFFFF"
                                    svgPath: "M6 14 L12 8 L18 14"
                                }

                                MouseArea {
                                    id: fPrevBadgeM
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.openFolderPreview(modelData.path, modelData.label, deskDelegate.x + deskDelegate.width + 6, deskDelegate.y);
                                    }
                                }
                            }
                        }
                    }

                    // Desktop Right-Click Context Menu (iOS Liquid Glass style)
                    Rectangle {
                        id: desktopCtxMenu
                        visible: opacity > 0.01
                        opacity: root.desktopMenuOpen ? 1 : 0
                        x: Math.max(8, Math.min(desktopCanvas.width - width - 8, root.desktopMenuX))
                        y: Math.max(8, Math.min(desktopCanvas.height - height - 8, root.desktopMenuY))
                        width: 236
                        height: dCtxCol.implicitHeight + 16
                        radius: 20
                        color: root.themeSurface
                        border.width: 1
                        border.color: root.themeRim
                        antialiasing: true
                        z: 30
                        scale: root.desktopMenuOpen ? 1.0 : 0.92
                        Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                        Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }

                        MouseArea {
                            anchors.fill: parent
                            onPressed: mouse => mouse.accepted = true
                        }

                        Column {
                            id: dCtxCol
                            anchors.fill: parent
                            anchors.margins: 8
                            spacing: 3

                            Repeater {
                                model: {
                                    const e = root.desktopMenuEntry;
                                    if (e) {
                                        const list = [{ label: "Open", action: "open", svg: "M5 12 L19 12 M13 6 L19 12 L13 18" }];
                                        if (e.path === "arcade://trash") {
                                            list.push({ label: "Empty Trash", action: "empty_trash", danger: true, svg: "M3 6 L21 6 M8 6 L8 4 L16 4 L16 6 M19 6 L18 20 L6 20 L5 6" });
                                        } else if (e.path !== "arcade://installer") {
                                            if (e.kind === "dir") {
                                                list.push({ label: "Preview Contents", action: "preview_folder", svg: "M1 12 S5 4 12 4 S23 12 23 12 S19 20 12 20 S1 12 1 12 Z M12 9 A3 3 0 1 0 12 15 A3 3 0 1 0 12 9" });
                                                list.push({ label: "Customize Folder", action: "customize_folder", svg: "M12 2 A10 10 0 0 0 12 22 A2 2 0 0 0 14 20 L14 19 A2 2 0 0 1 16 17 L18 17 A4 4 0 0 0 22 13 A10 10 0 0 0 12 2 Z" });
                                            }
                                            list.push({ label: "Rename", action: "rename", svg: "M12 20 L21 20 M16.5 3.5 A2.1 2.1 0 0 1 19.5 6.5 L7 19 L3 20 L4 16 Z" });
                                            list.push({ label: "Properties", action: "properties", svg: "M12 16 L12 12 M12 8 L12.01 8 M22 12 A10 10 0 1 1 2 12 A10 10 0 1 1 22 12 Z" });
                                            list.push({ label: "Move to Trash", action: "trash", danger: true, svg: "M3 6 L21 6 M8 6 L8 4 L16 4 L16 6 M19 6 L18 20 L6 20 L5 6" });
                                        }
                                        return list;
                                    }
                                    return [
                                        { label: "New Folder", action: "new_folder", svg: "M22 19 A2 2 0 0 1 20 21 L4 21 A2 2 0 0 1 2 19 L2 5 A2 2 0 0 1 4 3 L9 3 L11 6 L20 6 A2 2 0 0 1 22 8 Z M12 11 L12 17 M9 14 L15 14" },
                                        { label: "Open Terminal Here", action: "terminal", svg: "M4 17 L10 11 L4 5 M12 19 L20 19" },
                                        { label: "Change Wallpaper", action: "wallpaper", svg: "M21 19 L3 19 L3 5 L21 5 Z M3 15 L8 10 L13 15 M14 14 L17 11 L21 15" },
                                        { label: "Auto-Arrange Icons", action: "reset_layout", svg: "M4 4 L10 4 L10 10 L4 10 Z M14 4 L20 4 L20 10 L14 10 Z M4 14 L10 14 L10 20 L4 20 Z M14 14 L20 14 L20 20 L14 20 Z" },
                                        { label: "Refresh Desktop", action: "refresh", svg: "M23 4 L23 10 L17 10 M20.49 15 A9 9 0 1 1 18.37 5.64 L23 10" }
                                    ];
                                }

                                delegate: Rectangle {
                                    required property var modelData
                                    width: dCtxCol.width
                                    height: 34
                                    radius: 11
                                    color: dCtxRowM.containsMouse ? (modelData.danger ? "#28FB7185" : root.themeAccentSoft) : "transparent"
                                    Behavior on color { ColorAnimation { duration: 100 } }

                                    Row {
                                        anchors.verticalCenter: parent.verticalCenter
                                        anchors.left: parent.left
                                        anchors.leftMargin: 11
                                        spacing: 10

                                        VectorIcon {
                                            anchors.verticalCenter: parent.verticalCenter
                                            iconSize: 15
                                            strokeColor: modelData.danger ? "#FB7185" : root.themeTextPrimary
                                            svgPath: modelData.svg
                                        }

                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: modelData.label
                                            color: modelData.danger ? "#FB7185" : root.themeTextPrimary
                                            font.family: root.uiFont
                                            font.pixelSize: 13
                                            font.weight: Font.Medium
                                        }
                                    }

                                    MouseArea {
                                        id: dCtxRowM
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            const act = modelData.action;
                                            const entry = root.desktopMenuEntry;
                                            root.desktopMenuOpen = false;
                                            if (act === "open" && entry) {
                                                root.openDesktopEntry(entry);
                                            } else if (act === "preview_folder" && entry) {
                                                const pos = desktopCanvas.layoutMap[entry.path];
                                                root.openFolderPreview(entry.path, entry.label, pos ? (pos.x + 106) : root.desktopMenuX, pos ? pos.y : root.desktopMenuY);
                                            } else if (act === "new_folder") {
                                                root.promptModalMode = "new_folder";
                                                root.promptModalTitle = "Create New Folder";
                                                root.promptModalValue = "New Folder";
                                                root.promptModalTargetPath = "";
                                                root.promptModalIcon = "/usr/share/icons/ArcadeCandy/folders/blue.png";
                                                root.promptFolderPickerExpanded = false;
                                                root.promptModalOpen = true;
                                            } else if (act === "customize_folder" && entry) {
                                                root.promptModalMode = "customize_folder";
                                                root.promptModalTitle = "Customize Folder";
                                                root.promptModalValue = entry.label;
                                                root.promptModalTargetPath = entry.path;
                                                root.promptModalIcon = entry.iconPath || "/usr/share/icons/ArcadeCandy/folders/blue.png";
                                                root.promptFolderPickerExpanded = true;
                                                root.promptModalOpen = true;
                                            } else if (act === "rename" && entry) {
                                                root.promptModalMode = "rename";
                                                root.promptModalTitle = "Rename Item";
                                                const parts = entry.path.split("/");
                                                root.promptModalValue = parts[parts.length - 1] || entry.label;
                                                root.promptModalTargetPath = entry.path;
                                                root.promptFolderPickerExpanded = false;
                                                root.promptModalOpen = true;
                                            } else if (act === "properties" && entry) {
                                                root.openDesktopProperties(entry);
                                            } else if (act === "empty_trash") {
                                                Quickshell.execDetached(["sh", "-c", "rm -rf \"$HOME/.local/share/Trash/files/\"* \"$HOME/.local/share/Trash/info/\"* 2>/dev/null || true"]);
                                                desktopRefreshDelay.restart();
                                            } else if (act === "trash" && entry) {
                                                const sel = (root.selectedDesktopPaths || []).filter(p => p && p !== "arcade://installer");
                                                const targets = (sel.length > 1 && sel.indexOf(entry.path) !== -1) ? sel : [entry.path];
                                                root.confirmModalTargets = targets;
                                                root.confirmModalTargetPath = targets[0];
                                                if (targets.length === 1) {
                                                    root.confirmModalTitle = "Move to Trash?";
                                                    root.confirmModalMessage = "Are you sure you want to move \"" + entry.label + "\" to the Trash?";
                                                } else {
                                                    root.confirmModalTitle = "Move " + targets.length + " Items to Trash?";
                                                    root.confirmModalMessage = "Are you sure you want to move these " + targets.length + " selected items to the Trash?";
                                                }
                                                root.confirmModalOpen = true;
                                            } else if (act === "terminal") {
                                                Quickshell.execDetached(["sh", "-c", "cd \"$HOME/Desktop\" && nohup kgx >/dev/null 2>&1 &"]);
                                            } else if (act === "wallpaper") {
                                                root.openWallpaperPicker();
                                            } else if (act === "reset_layout") {
                                                root.desktopPositions = ({});
                                                root.saveDesktopPositions();
                                            } else if (act === "refresh") {
                                                if (!desktopEntriesProc.running) desktopEntriesProc.running = true;
                                            }
                                        }
                                    }
                                }
                            }

                            // Desktop Icon Size Selector (Small / Medium / Large)
                            Rectangle {
                                visible: !root.desktopMenuEntry
                                width: dCtxCol.width
                                height: 1
                                color: root.themeRim
                            }

                            Row {
                                visible: !root.desktopMenuEntry
                                width: dCtxCol.width
                                height: 32
                                spacing: 4

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    leftPadding: 10
                                    text: "Icons"
                                    color: root.themeTextMuted
                                    font.family: root.uiFont
                                    font.pixelSize: 11
                                    font.weight: Font.SemiBold
                                    width: 48
                                }

                                Repeater {
                                    model: [
                                        { label: "S", size: 36 },
                                        { label: "M", size: 48 },
                                        { label: "L", size: 64 }
                                    ]
                                    delegate: Rectangle {
                                        required property var modelData
                                        readonly property bool isCur: root.desktopIconSize === modelData.size
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 46
                                        height: 24
                                        radius: 8
                                        color: isCur ? root.themeAccentSoft : (szM.containsMouse ? root.themePillHover : root.themePillBg)
                                        border.width: isCur ? 1 : 0
                                        border.color: root.themeAccent

                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData.label
                                            color: root.themeTextPrimary
                                            font.family: root.uiFont
                                            font.pixelSize: 11
                                            font.weight: Font.SemiBold
                                        }

                                        MouseArea {
                                            id: szM
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.desktopIconSize = modelData.size
                                        }
                                    }
                                }
                            }

                            // Sort By & Arrange Controls (Name/Type, Col/Row)
                            Row {
                                visible: !root.desktopMenuEntry
                                width: dCtxCol.width
                                height: 30
                                spacing: 4

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    leftPadding: 10
                                    text: "Sort"
                                    color: root.themeTextMuted
                                    font.family: root.uiFont
                                    font.pixelSize: 11
                                    font.weight: Font.SemiBold
                                    width: 48
                                }

                                Repeater {
                                    model: [
                                        { label: "Name", key: "name" },
                                        { label: "Folders", key: "type" }
                                    ]
                                    delegate: Rectangle {
                                        required property var modelData
                                        readonly property bool isCur: root.desktopSortBy === modelData.key
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 72
                                        height: 24
                                        radius: 8
                                        color: isCur ? root.themeAccentSoft : (srtM.containsMouse ? root.themePillHover : root.themePillBg)
                                        border.width: isCur ? 1 : 0
                                        border.color: root.themeAccent

                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData.label
                                            color: root.themeTextPrimary
                                            font.family: root.uiFont
                                            font.pixelSize: 11
                                            font.weight: Font.SemiBold
                                        }

                                        MouseArea {
                                            id: srtM
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                root.desktopSortBy = modelData.key;
                                                if (!desktopEntriesProc.running) desktopEntriesProc.running = true;
                                            }
                                        }
                                    }
                                }
                            }

                            Row {
                                visible: !root.desktopMenuEntry
                                width: dCtxCol.width
                                height: 30
                                spacing: 4

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    leftPadding: 10
                                    text: "Grid"
                                    color: root.themeTextMuted
                                    font.family: root.uiFont
                                    font.pixelSize: 11
                                    font.weight: Font.SemiBold
                                    width: 48
                                }

                                Repeater {
                                    model: [
                                        { label: "Cols", key: "columns" },
                                        { label: "Rows", key: "rows" }
                                    ]
                                    delegate: Rectangle {
                                        required property var modelData
                                        readonly property bool isCur: root.desktopArrange === modelData.key
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 72
                                        height: 24
                                        radius: 8
                                        color: isCur ? root.themeAccentSoft : (arrM.containsMouse ? root.themePillHover : root.themePillBg)
                                        border.width: isCur ? 1 : 0
                                        border.color: root.themeAccent

                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData.label
                                            color: root.themeTextPrimary
                                            font.family: root.uiFont
                                            font.pixelSize: 11
                                            font.weight: Font.SemiBold
                                        }

                                        MouseArea {
                                            id: arrM
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.desktopArrange = modelData.key
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // KDE-Style Floating Folder Preview Popup
                    Rectangle {
                        id: folderPreviewPopup
                        visible: opacity > 0.01
                        opacity: root.folderPreviewOpen ? 1 : 0
                        x: Math.max(8, Math.min(desktopCanvas.width - width - 8, root.folderPreviewX))
                        y: Math.max(8, Math.min(desktopCanvas.height - height - 8, root.folderPreviewY))
                        width: 316
                        height: Math.min(300, fpCol.implicitHeight + 24)
                        radius: 20
                        color: root.themeSurface
                        border.width: 1
                        border.color: root.themeRim
                        antialiasing: true
                        z: 28
                        scale: root.folderPreviewOpen ? 1.0 : 0.92
                        Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                        Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }

                        MouseArea {
                            anchors.fill: parent
                            onPressed: mouse => mouse.accepted = true
                        }

                        Column {
                            id: fpCol
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 10

                            Row {
                                width: folderPreviewPopup.width - 24
                                spacing: 8

                                Text {
                                    width: folderPreviewPopup.width - 80
                                    elide: Text.ElideRight
                                    text: root.folderPreviewTitle
                                    color: root.themeTextPrimary
                                    font.family: root.uiFont
                                    font.pixelSize: 13
                                    font.weight: Font.Bold
                                }

                                Text {
                                    text: "Open"
                                    color: root.themeAccent
                                    font.family: root.uiFont
                                    font.pixelSize: 12
                                    font.weight: Font.SemiBold

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            root.folderPreviewOpen = false;
                                            Quickshell.execDetached(["sh", "-c", "xdg-open \"" + root.folderPreviewPath + "\" >/dev/null 2>&1 &"]);
                                        }
                                    }
                                }
                            }

                            Text {
                                visible: root.folderPreviewItems.length === 0
                                width: folderPreviewPopup.width - 24
                                horizontalAlignment: Text.AlignHCenter
                                topPadding: 14
                                bottomPadding: 14
                                text: "Empty Folder"
                                color: root.themeTextMuted
                                font.family: root.uiFont
                                font.pixelSize: 12
                            }

                            Flickable {
                                visible: root.folderPreviewItems.length > 0
                                width: folderPreviewPopup.width - 24
                                height: Math.min(230, fpGrid.implicitHeight)
                                contentWidth: width
                                contentHeight: fpGrid.implicitHeight
                                clip: true

                                Grid {
                                    id: fpGrid
                                    width: parent.width
                                    columns: 3
                                    spacing: 8

                                    Repeater {
                                        model: root.folderPreviewItems

                                        delegate: Rectangle {
                                            required property var modelData
                                            width: (fpGrid.width - 16) / 3
                                            height: 68
                                            radius: 10
                                            color: fpItemM.containsMouse ? root.themePillHover : "transparent"

                                            Column {
                                                anchors.centerIn: parent
                                                spacing: 4

                                                Image {
                                                    anchors.horizontalCenter: parent.horizontalCenter
                                                    width: 34
                                                    height: 34
                                                    source: modelData.iconPath ? ("file://" + root.themedIconPath(modelData.iconPath)) : ""
                                                    fillMode: Image.PreserveAspectFit
                                                    smooth: true
                                                    visible: status === Image.Ready
                                                }

                                                VectorIcon {
                                                    anchors.horizontalCenter: parent.horizontalCenter
                                                    visible: !modelData.iconPath
                                                    iconSize: 24
                                                    strokeColor: modelData.kind === "dir" ? "#60A5FA" : root.themeTextPrimary
                                                    svgPath: modelData.kind === "dir"
                                                        ? "M 3 7 L 3 19 L 21 19 L 21 9 L 12 9 L 10 7 Z"
                                                        : "M 6 3 L 14 3 L 19 8 L 19 21 L 6 21 Z M 14 3 L 14 8 L 19 8"
                                                }

                                                Text {
                                                    anchors.horizontalCenter: parent.horizontalCenter
                                                    width: 82
                                                    horizontalAlignment: Text.AlignHCenter
                                                    elide: Text.ElideRight
                                                    text: modelData.label
                                                    color: root.themeTextPrimary
                                                    font.family: root.uiFont
                                                    font.pixelSize: 10
                                                }
                                            }

                                            MouseArea {
                                                id: fpItemM
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    if (modelData.kind === "dir") {
                                                        root.openFolderPreview(modelData.path, modelData.label, folderPreviewPopup.x + 24, folderPreviewPopup.y + 24);
                                                    } else {
                                                        root.folderPreviewOpen = false;
                                                        Quickshell.execDetached(["sh", "-c", "xdg-open \"" + modelData.path + "\" >/dev/null 2>&1 &"]);
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Timer {
                        id: desktopRefreshDelay
                        interval: 220
                        onTriggered: if (!desktopEntriesProc.running) desktopEntriesProc.running = true
                    }
                }
            }

            // 7. macOS Tahoe-Style Centered Spotlight Popup Launcher (Ctrl+Space / Super+Space / Dock Menu)
            PanelWindow {
                visible: screenScope.isPrimary && appMenuCard.opacity > 0.01
                screen: screenScope.modelData
                color: "transparent"
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.keyboardFocus: root.appMenuOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
                exclusionMode: ExclusionMode.Ignore
                anchors { top: true; bottom: true; left: true; right: true }

                onVisibleChanged: {
                    if (visible) {
                        launcherInput.forceActiveFocus();
                        if (root.wallpapers.length === 0 && !wallpapersProc.running)
                            wallpapersProc.running = true;
                    }
                }

                // Click outside the Spotlight popup to dismiss
                MouseArea {
                    anchors.fill: parent
                    onClicked: root.appMenuOpen = false
                }

                Item {
                    id: appMenuCard
                    anchors.centerIn: parent
                    readonly property int bodyWidth: root.isWallpaperMode ? 900 : (root.isThemeMode ? 600 : 820)
                    readonly property int bodyHeight: root.isWallpaperMode ? 280 : (root.isThemeMode ? 270 : 540)
                    width: bodyWidth
                    height: bodyHeight
                    scale: root.appMenuOpen ? 1.0 : 0.96
                    opacity: root.appMenuOpen ? 1.0 : 0.0

                    Behavior on width { NumberAnimation { duration: 240; easing.type: Easing.OutQuint } }
                    Behavior on height { NumberAnimation { duration: 240; easing.type: Easing.OutQuint } }
                    Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                    Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                    Rectangle {
                        id: launcherBody
                        anchors.fill: parent
                        radius: 26
                        color: root.themeSurfaceSolid
                        border.width: 1
                        border.color: root.themeRim
                        clip: true

                        // Swallow background clicks inside Spotlight popup
                        MouseArea {
                            anchors.fill: parent
                            onPressed: mouse => mouse.accepted = true
                        }

                        // Top Spotlight Search Header
                        Item {
                            id: searchHeader
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.right: parent.right
                            height: 60

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 20
                                anchors.rightMargin: 18
                                spacing: 14

                                // Spotlight / Applications icon badge
                                Rectangle {
                                    Layout.preferredWidth: 28
                                    Layout.preferredHeight: 28
                                    Layout.alignment: Qt.AlignVCenter
                                    radius: 8
                                    color: root.themeAccentSoft
                                    border.width: 1
                                    border.color: root.themeAccent

                                    VectorIcon {
                                        anchors.centerIn: parent
                                        iconSize: 15
                                        strokeColor: root.themeAccent
                                        svgPath: root.isThemeMode
                                            ? "M12 2 A10 10 0 0 0 12 22 A2 2 0 0 0 14 20 L14 19 A2 2 0 0 1 16 17 L18 17 A4 4 0 0 0 22 13 A10 10 0 0 0 12 2 Z"
                                            : (root.isWallpaperMode
                                                ? "M4 5 L20 5 L20 19 L4 19 Z M8.5 10 A1.5 1.5 0 1 0 8.5 10.01 M20 15 L15 10 L5 19"
                                                : "M11 3 A8 8 0 1 0 11 19 A8 8 0 1 0 11 3 M21 21 L16.65 16.65")
                                    }
                                }

                                TextInput {
                                    id: launcherInput
                                    Layout.fillWidth: true
                                    Layout.alignment: Qt.AlignVCenter
                                    color: root.themeTextPrimary
                                    font.family: root.uiFont
                                    font.pixelSize: 22
                                    font.weight: Font.Medium
                                    selectionColor: root.themeAccentSoft
                                    text: root.appSearchQuery
                                    onTextChanged: {
                                        root.appSearchQuery = text;
                                        root.launcherSelectedIndex = 0;
                                        if (root.isWallpaperMode) {
                                            root.wallpaperSelectedIndex = 0;
                                            for (let i = 0; i < root.wallpapers.length; i++) {
                                                if (root.wallpapers[i].path === root.activeWallpaper) {
                                                    root.wallpaperSelectedIndex = i;
                                                    break;
                                                }
                                            }
                                        }
                                    }

                                    Keys.onLeftPressed: event => {
                                        if (root.isWallpaperMode) {
                                            const total = root.wallpapers.length + 1;
                                            root.wallpaperSelectedIndex = Math.max(0, Math.min(total - 1, root.wallpaperSelectedIndex - 1));
                                            wallpaperCarousel.positionViewAtIndex(root.wallpaperSelectedIndex, ListView.Contain);
                                            event.accepted = true;
                                        } else if (root.launcherResults.length > 0 && text.length === 0) {
                                            root.launcherSelectedIndex = Math.max(0, root.launcherSelectedIndex - 1);
                                            event.accepted = true;
                                        }
                                    }
                                    Keys.onRightPressed: event => {
                                        if (root.isWallpaperMode) {
                                            const total = root.wallpapers.length + 1;
                                            root.wallpaperSelectedIndex = Math.max(0, Math.min(total - 1, root.wallpaperSelectedIndex + 1));
                                            wallpaperCarousel.positionViewAtIndex(root.wallpaperSelectedIndex, ListView.Contain);
                                            event.accepted = true;
                                        } else if (root.launcherResults.length > 0 && text.length === 0) {
                                            root.launcherSelectedIndex = Math.min(root.launcherResults.length - 1, root.launcherSelectedIndex + 1);
                                            event.accepted = true;
                                        }
                                    }
                                    Keys.onUpPressed: {
                                        if (!root.isWallpaperMode && !root.isThemeMode && root.launcherResults.length > 0) {
                                            const step = root.launcherSelectedIndex >= root.launcherApps.length ? 4 : 6;
                                            root.launcherSelectedIndex = Math.max(0, root.launcherSelectedIndex - step);
                                        }
                                    }
                                    Keys.onDownPressed: {
                                        if (!root.isWallpaperMode && !root.isThemeMode && root.launcherResults.length > 0) {
                                            const step = root.launcherSelectedIndex >= root.launcherApps.length ? 4 : 6;
                                            root.launcherSelectedIndex = Math.min(root.launcherResults.length - 1, root.launcherSelectedIndex + step);
                                        }
                                    }
                                    Keys.onReturnPressed: {
                                        if (root.isWallpaperMode) {
                                            if (root.wallpaperSelectedIndex === root.wallpapers.length) {
                                                if (!addWallpaperProc.running)
                                                    addWallpaperProc.running = true;
                                            } else if (root.wallpaperSelectedIndex >= 0 && root.wallpaperSelectedIndex < root.wallpapers.length) {
                                                root.setWallpaper(root.wallpapers[root.wallpaperSelectedIndex].path);
                                            }
                                        } else if (root.launcherResults.length > 0) {
                                            const idx = Math.max(0, Math.min(root.launcherResults.length - 1, root.launcherSelectedIndex));
                                            root.executeLauncherItem(root.launcherResults[idx]);
                                        }
                                    }
                                    Keys.onEscapePressed: root.appMenuOpen = false

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: "Applications"
                                        color: root.themeTextMuted
                                        font.family: root.uiFont
                                        font.pixelSize: 22
                                        font.weight: Font.Medium
                                        visible: parent.text.length === 0
                                    }
                                }

                                // Clear search button
                                Rectangle {
                                    visible: root.appSearchQuery.length > 0
                                    Layout.preferredWidth: 26
                                    Layout.preferredHeight: 26
                                    Layout.alignment: Qt.AlignVCenter
                                    radius: 13
                                    color: clearM.containsMouse ? root.themePillHover : root.themePillBg
                                    border.width: 1
                                    border.color: root.themeRim

                                    VectorIcon {
                                        anchors.centerIn: parent
                                        iconSize: 12
                                        strokeColor: root.themeTextMuted
                                        svgPath: "M18 6 L6 18 M6 6 L18 18"
                                    }
                                    MouseArea {
                                        id: clearM
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            root.appSearchQuery = "";
                                            launcherInput.forceActiveFocus();
                                        }
                                    }
                                }

                                // Quick System Options / More (...) button
                                Rectangle {
                                    Layout.preferredWidth: 28
                                    Layout.preferredHeight: 28
                                    Layout.alignment: Qt.AlignVCenter
                                    radius: 14
                                    color: root.launcherCategory === "System Options"
                                        ? root.themeAccentSoft
                                        : (moreBtnM.containsMouse ? root.themePillHover : root.themePillBg)
                                    border.width: 1
                                    border.color: root.launcherCategory === "System Options" ? root.themeAccent : root.themeRim

                                    Row {
                                        anchors.centerIn: parent
                                        spacing: 2.5
                                        Repeater {
                                            model: 3
                                            delegate: Rectangle {
                                                width: 3
                                                height: 3
                                                radius: 1.5
                                                color: root.launcherCategory === "System Options" ? root.themeAccent : root.themeTextMuted
                                            }
                                        }
                                    }

                                    MouseArea {
                                        id: moreBtnM
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (root.isThemeMode || root.isWallpaperMode)
                                                root.appSearchQuery = "";
                                            root.launcherCategory = (root.launcherCategory === "System Options") ? "All" : "System Options";
                                            root.launcherSelectedIndex = 0;
                                            launcherInput.forceActiveFocus();
                                        }
                                    }
                                }
                            }
                        }

                        // Subtle divider under search header
                        Rectangle {
                            id: searchDivider
                            anchors.top: searchHeader.bottom
                            anchors.left: parent.left
                            anchors.right: parent.right
                            height: 1
                            color: root.themeRim
                        }

                        // Category Filter Pills Row
                        Flickable {
                            id: categoryBar
                            visible: !root.isWallpaperMode && !root.isThemeMode
                            anchors.top: searchDivider.bottom
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.leftMargin: 18
                            anchors.rightMargin: 18
                            height: 44
                            contentWidth: Math.max(width, catRow.implicitWidth)
                            clip: true
                            interactive: contentWidth > width

                            Row {
                                id: catRow
                                anchors.centerIn: parent
                                spacing: 8

                                Repeater {
                                    model: root.launcherCategories
                                    delegate: Rectangle {
                                        required property string modelData
                                        readonly property bool active: root.launcherCategory === modelData
                                        height: 28
                                        width: catLbl.implicitWidth + 24
                                        radius: 14
                                        color: active ? root.themePillHover : (catM.containsMouse ? root.themePillHover : root.themePillBg)
                                        border.width: 1
                                        border.color: active ? root.themeAccent : root.themeRim

                                        Text {
                                            id: catLbl
                                            anchors.centerIn: parent
                                            text: modelData
                                            color: active ? root.themeTextPrimary : root.themeTextMuted
                                            font.family: root.uiFont
                                            font.pixelSize: 11
                                            font.weight: active ? Font.SemiBold : Font.Medium
                                        }

                                        MouseArea {
                                            id: catM
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                root.launcherCategory = modelData;
                                                root.launcherSelectedIndex = 0;
                                                launcherInput.forceActiveFocus();
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // Theme & Custom Color Picker Drawer ('theme')
                        Column {
                            visible: root.isThemeMode
                            anchors.top: searchDivider.bottom
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            anchors.margins: 20
                            spacing: 16

                            // Row 1: Dynamic (Wallpaper) + Light + Dark pills
                            Row {
                                anchors.horizontalCenter: parent.horizontalCenter
                                spacing: 10

                                Rectangle {
                                    height: 34; width: dynLbl.implicitWidth + 28; radius: 17
                                    color: root.dynamicTheme ? root.themeAccentSoft : root.themePillBg
                                    border.width: 1; border.color: root.dynamicTheme ? root.themeAccent : root.themeRim
                                    Text {
                                        id: dynLbl; anchors.centerIn: parent
                                        text: "Dynamic (Wallpaper)"
                                        color: root.themeTextPrimary; font.family: root.uiFont; font.pixelSize: 12; font.weight: Font.SemiBold
                                    }
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            root.dynamicTheme = true;
                                            root.updateAdaptiveTheme(root.activeWallpaper);
                                        }
                                    }
                                }

                                Rectangle {
                                    height: 34; width: 84; radius: 17
                                    color: !root.isDarkTheme ? root.themeAccentSoft : root.themePillBg
                                    border.width: 1; border.color: !root.isDarkTheme ? root.themeAccent : root.themeRim
                                    Text {
                                        anchors.centerIn: parent; text: "Light"
                                        color: root.themeTextPrimary; font.family: root.uiFont; font.pixelSize: 12; font.weight: Font.SemiBold
                                    }
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: root.setLightDarkMode(false)
                                    }
                                }

                                Rectangle {
                                    height: 34; width: 84; radius: 17
                                    color: root.isDarkTheme ? root.themeAccentSoft : root.themePillBg
                                    border.width: 1; border.color: root.isDarkTheme ? root.themeAccent : root.themeRim
                                    Text {
                                        anchors.centerIn: parent; text: "Dark"
                                        color: root.themeTextPrimary; font.family: root.uiFont; font.pixelSize: 12; font.weight: Font.SemiBold
                                    }
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: root.setLightDarkMode(true)
                                    }
                                }
                            }

                            // Row 2: Curated Accent Color Swatches
                            Row {
                                anchors.horizontalCenter: parent.horizontalCenter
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
                                        readonly property bool isCurrent: !root.dynamicTheme && Math.abs(root.customHue - modelData.hue) < 8
                                        width: 30; height: 30; radius: 15
                                        color: modelData.hex
                                        border.width: isCurrent ? 3 : 1
                                        border.color: isCurrent ? "#FFFFFF" : root.themeRim
                                        scale: swatchM.containsMouse ? 1.15 : 1.0
                                        Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

                                        MouseArea {
                                            id: swatchM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                            onClicked: root.setCustomAccentHue(modelData.hue)
                                        }
                                    }
                                }
                            }

                            // Row 3: Continuous Full-Spectrum Custom Color Picker Slider
                            Item {
                                width: parent.width - 20
                                height: 26
                                anchors.horizontalCenter: parent.horizontalCenter

                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width
                                    height: 14
                                    radius: 7
                                    border.width: 1
                                    border.color: root.themeRim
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
                                    x: Math.max(0, Math.min(parent.width - width, (root.customHue / 360.0) * (parent.width - width)))
                                    color: root.themeAccent
                                    border.width: 2.5
                                    border.color: "#FFFFFF"
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: mouse => root.setCustomAccentHue((mouse.x / width) * 360.0)
                                    onPositionChanged: mouse => {
                                        if (pressed)
                                            root.setCustomAccentHue((mouse.x / width) * 360.0);
                                    }
                                }
                            }
                        }

                        // Caelestia-Style Horizontal Wallpaper Carousel + '+' Add Wallpaper Button
                        ListView {
                            id: wallpaperCarousel
                            visible: root.isWallpaperMode
                            anchors.top: searchDivider.bottom
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            anchors.margins: 16
                            orientation: ListView.Horizontal
                            spacing: 10
                            clip: true
                            model: root.wallpapers.concat([{ isAddButton: true, name: "Add Wallpaper", path: "" }])

                            delegate: Item {
                                required property var modelData
                                required property int index
                                readonly property bool isActiveWp: !modelData.isAddButton && modelData.path === root.activeWallpaper
                                readonly property bool isSelectedWp: index === root.wallpaperSelectedIndex || wpMouse.containsMouse
                                width: modelData.isAddButton ? 132 : 176
                                height: wallpaperCarousel.height

                                Item {
                                    anchors.fill: parent
                                    anchors.margins: 5
                                    scale: isSelectedWp ? 1.03 : 1.0
                                    Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: 14
                                        color: modelData.isAddButton
                                            ? (isSelectedWp ? root.themeAccentSoft : root.themePillBg)
                                            : root.themePillBg
                                    }

                                    Image {
                                        anchors.fill: parent
                                        anchors.margins: 4
                                        source: modelData.isAddButton ? "" : ("file://" + modelData.path)
                                        fillMode: Image.PreserveAspectCrop
                                        asynchronous: true
                                        visible: !modelData.isAddButton
                                    }

                                    // Bottom label bar inset cleanly inside image frame
                                    Rectangle {
                                        visible: !modelData.isAddButton
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.bottom: parent.bottom
                                        anchors.margins: 4
                                        height: 26
                                        color: "#BA100C10"

                                        Text {
                                            anchors.centerIn: parent
                                            width: parent.width - 12
                                            elide: Text.ElideRight
                                            horizontalAlignment: Text.AlignHCenter
                                            text: modelData.name
                                            color: "#F8FAFC"
                                            font.family: root.uiFont
                                            font.pixelSize: 11
                                            font.weight: isActiveWp ? Font.Bold : Font.Medium
                                        }
                                    }

                                    // '+' Add Own Wallpaper Button
                                    Column {
                                        visible: Boolean(modelData.isAddButton)
                                        anchors.centerIn: parent
                                        spacing: 8

                                        Rectangle {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            width: 40
                                            height: 40
                                            radius: 20
                                            color: root.themeAccentSoft
                                            border.width: 1
                                            border.color: root.themeAccent

                                            VectorIcon {
                                                anchors.centerIn: parent
                                                iconSize: 18
                                                strokeColor: root.themeAccent
                                                svgPath: "M12 5 L12 19 M5 12 L19 12"
                                            }
                                        }

                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            text: "Add Wallpaper"
                                            color: root.themeTextPrimary
                                            font.family: root.uiFont
                                            font.pixelSize: 11
                                            font.weight: Font.SemiBold
                                        }
                                    }

                                    // Selection & Active Border Overlay (drawn above image so rounded corners stay crisp)
                                    Rectangle {
                                        anchors.fill: parent
                                        radius: 14
                                        color: "transparent"
                                        border.width: isActiveWp ? 2.5 : (isSelectedWp ? 2 : 1)
                                        border.color: isActiveWp ? root.themeAccent : (isSelectedWp ? root.themeTextPrimary : root.themeRim)
                                    }

                                    MouseArea {
                                        id: wpMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onEntered: root.wallpaperSelectedIndex = index
                                        onClicked: {
                                            root.wallpaperSelectedIndex = index;
                                            if (modelData.isAddButton) {
                                                if (!addWallpaperProc.running)
                                                    addWallpaperProc.running = true;
                                            } else {
                                                root.setWallpaper(modelData.path);
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // Spotlight Applications Grid + System Options Division
                        Flickable {
                            id: spotlightScroll
                            visible: !root.isWallpaperMode && !root.isThemeMode
                            anchors.top: categoryBar.bottom
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            anchors.leftMargin: 22
                            anchors.rightMargin: 22
                            anchors.bottomMargin: 18
                            anchors.topMargin: 6
                            contentWidth: width
                            contentHeight: spotlightContent.implicitHeight
                            clip: true

                            Column {
                                id: spotlightContent
                                width: spotlightScroll.width
                                spacing: 16

                                // Applications Icon Grid (6 columns)
                                Grid {
                                    visible: root.launcherApps.length > 0
                                    width: parent.width
                                    columns: 6
                                    columnSpacing: 10
                                    rowSpacing: 12

                                    Repeater {
                                        model: root.launcherApps
                                        delegate: Rectangle {
                                            required property var modelData
                                            required property int index
                                            readonly property bool isHighlighted: index === root.launcherSelectedIndex || appTileM.containsMouse
                                            width: (spotlightContent.width - 50) / 6
                                            height: 100
                                            radius: 14
                                            color: isHighlighted ? root.themePillHover : "transparent"
                                            border.width: index === root.launcherSelectedIndex ? 1 : 0
                                            border.color: root.themeAccent
                                            Behavior on color { ColorAnimation { duration: 100 } }

                                            Column {
                                                anchors.centerIn: parent
                                                width: parent.width - 10
                                                spacing: 8

                                                Rectangle {
                                                    anchors.horizontalCenter: parent.horizontalCenter
                                                    width: 56
                                                    height: 56
                                                    radius: 15
                                                    readonly property bool hasArcadeTile: Boolean(root.resolveArcadeIcon(modelData.desktopFile || "", modelData.name || ""))
                                                    color: hasArcadeTile ? "transparent" : (root.isDarkTheme ? "#161820" : "#FFFFFF")
                                                    border.width: hasArcadeTile ? 0 : 1
                                                    border.color: root.isDarkTheme ? "#28FFFFFF" : "#18000000"

                                                    Image {
                                                        id: spotlightImg
                                                        anchors.centerIn: parent
                                                        width: 44
                                                        height: 44
                                                        source: {
                                                            const arcade = root.resolveArcadeIcon(modelData.desktopFile || "", modelData.name || "");
                                                            const chosen = arcade || modelData.iconPath || "";
                                                            return chosen ? ("file://" + root.themedIconPath(chosen)) : "";
                                                        }
                                                        fillMode: Image.PreserveAspectFit
                                                        smooth: true
                                                        visible: status === Image.Ready
                                                    }

                                                    VectorIcon {
                                                        anchors.centerIn: parent
                                                        iconSize: 26
                                                        strokeColor: root.themeTextPrimary
                                                        svgPath: root.fallbackSvgForApp(modelData.desktopFile || "", modelData.name)
                                                        visible: spotlightImg.status !== Image.Ready
                                                    }
                                                }

                                                Text {
                                                    width: parent.width
                                                    horizontalAlignment: Text.AlignHCenter
                                                    elide: Text.ElideRight
                                                    text: modelData.name
                                                    color: root.themeTextPrimary
                                                    font.family: root.uiFont
                                                    font.pixelSize: 11
                                                    font.weight: Font.Medium
                                                }
                                            }

                                            MouseArea {
                                                id: appTileM
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onEntered: root.launcherSelectedIndex = index
                                                onClicked: root.executeLauncherItem(modelData)
                                            }
                                        }
                                    }
                                }

                                // System Options Division (Lock Screen, Change Session, Theme, Wallpaper, Power)
                                Column {
                                    visible: root.launcherCmds.length > 0
                                    width: parent.width
                                    spacing: 10

                                    Rectangle {
                                        visible: root.launcherApps.length > 0
                                        width: parent.width
                                        height: 1
                                        color: root.themeRim
                                    }

                                    Text {
                                        text: "SYSTEM OPTIONS"
                                        color: root.themeTextMuted
                                        font.family: root.uiFont
                                        font.pixelSize: 10
                                        font.weight: Font.Bold
                                        font.letterSpacing: 0.8
                                    }

                                    Grid {
                                        width: parent.width
                                        columns: 4
                                        columnSpacing: 10
                                        rowSpacing: 10

                                        Repeater {
                                            model: root.launcherCmds
                                            delegate: Rectangle {
                                                required property var modelData
                                                required property int index
                                                readonly property int globalIdx: root.launcherApps.length + index
                                                readonly property bool isHighlighted: globalIdx === root.launcherSelectedIndex || sysTileM.containsMouse
                                                width: (spotlightContent.width - 30) / 4
                                                height: 52
                                                radius: 14
                                                color: isHighlighted ? root.themePillHover : root.themePillBg
                                                border.width: 1
                                                border.color: globalIdx === root.launcherSelectedIndex ? root.themeAccent : root.themeRim
                                                Behavior on color { ColorAnimation { duration: 100 } }

                                                Row {
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    anchors.left: parent.left
                                                    anchors.leftMargin: 12
                                                    anchors.right: parent.right
                                                    anchors.rightMargin: 10
                                                    spacing: 10

                                                    Rectangle {
                                                        anchors.verticalCenter: parent.verticalCenter
                                                        width: 30
                                                        height: 30
                                                        radius: 9
                                                        color: root.themeAccentSoft

                                                        VectorIcon {
                                                            anchors.centerIn: parent
                                                            iconSize: 16
                                                            strokeColor: root.themeAccent
                                                            svgPath: modelData.svg
                                                        }
                                                    }

                                                    Text {
                                                        anchors.verticalCenter: parent.verticalCenter
                                                        width: parent.width - 42
                                                        elide: Text.ElideRight
                                                        text: modelData.name
                                                        color: root.themeTextPrimary
                                                        font.family: root.uiFont
                                                        font.pixelSize: 12
                                                        font.weight: Font.SemiBold
                                                    }
                                                }

                                                MouseArea {
                                                    id: sysTileM
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onEntered: root.launcherSelectedIndex = globalIdx
                                                    onClicked: root.executeLauncherItem(modelData)
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        Text {
                            anchors.centerIn: spotlightScroll
                            visible: !root.isWallpaperMode && !root.isThemeMode && root.launcherResults.length === 0
                            text: "No matching apps or system options"
                            color: root.themeTextMuted
                            font.family: root.uiFont
                            font.pixelSize: 13
                        }
                    }
                }
            }

            // 8. Floating Bottom Dock (submerges to bottom edge in Dodge mode & reveals on bottom-edge hover even in fullscreen)
            Timer {
                id: dockLeaveTimer
                interval: 420
                onTriggered: root.dockEdgeHovered = false
            }

            PanelWindow {
                id: bottomDockWindow
                readonly property bool dockSubmerged: root.dockVisibility === "dodge" && root.isAppMaximized && !root.dockEdgeHovered && !root.dockSettingsOpen && !root.dockMenuOpen && !root.dockPreviewOpen
                visible: screenScope.isPrimary
                screen: screenScope.modelData
                color: "transparent"
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
                exclusionMode: ExclusionMode.Ignore
                margins.bottom: dockSubmerged ? 0 : (root.dockFloating ? 14 : 0)
                margins.left: root.dockAlign === "left" ? 20 : 0
                margins.right: root.dockAlign === "right" ? 20 : 0
                anchors {
                    bottom: true
                    left: root.dockAlign === "left" || root.dockWidthMode === "fill"
                    right: root.dockAlign === "right" || root.dockWidthMode === "fill"
                }
                implicitWidth: root.dockWidthMode === "fill" ? 1200 : Math.max(bottomActionDock.width + 64, 360)
                implicitHeight: dockSubmerged ? 12 : (root.dockIconSize + 84)

                // Always-active bottom-edge trigger strip (reveals submerged dock even over fullscreen windows)
                Item {
                    id: edgeTriggerStrip
                    anchors.bottom: parent.bottom
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.max(260, bottomActionDock.width)
                    height: 12
                    z: 60

                    Rectangle {
                        visible: bottomDockWindow.dockSubmerged
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 3
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 48
                        height: 4
                        radius: 2
                        color: root.themeTextMuted
                        opacity: 0.45
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.NoButton
                        onEntered: {
                            dockLeaveTimer.stop();
                            root.dockEdgeHovered = true;
                        }
                    }
                }

                Item {
                    id: bottomActionDock
                    anchors.bottom: parent.bottom
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: root.dockWidthMode === "fill" ? (parent.width - 36) : (dockContentRow.implicitWidth + 28)
                    height: root.dockIconSize + 24
                    opacity: root.appMenuOpen ? 0 : (bottomDockWindow.dockSubmerged ? 0.0 : root.uiEnter)
                    Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                    transform: Translate {
                        y: bottomDockWindow.dockSubmerged ? (bottomActionDock.height + 24) : ((1.0 - root.uiEnter) * 48)
                        Behavior on y { NumberAnimation { duration: 260; easing.type: Easing.OutQuint } }
                    }

                    Behavior on height { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                    HoverHandler {
                        onHoveredChanged: {
                            if (hovered) {
                                dockLeaveTimer.stop();
                                root.dockEdgeHovered = true;
                            } else {
                                dockLeaveTimer.restart();
                            }
                        }
                    }

                    WheelHandler {
                        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                        onWheel: event => {
                            const step = event.angleDelta.y > 0 ? 3 : -3;
                            root.dockIconSize = Math.max(36, Math.min(68, root.dockIconSize + step));
                        }
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: root.dockFloating ? 24 : 14
                        color: root.dockTranslucent ? root.themeSurface : root.themeSurfaceSolid
                        border.width: 1
                        border.color: root.themeRim
                        antialiasing: true

                        // Subtle macOS Liquid Glass top inner highlight sheen
                        Rectangle {
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.topMargin: 1
                            anchors.leftMargin: parent.radius * 0.65
                            anchors.rightMargin: parent.radius * 0.65
                            height: 1
                            color: root.isDarkTheme ? "#28FFFFFF" : "#66FFFFFF"
                        }

                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.RightButton
                            onClicked: mouse => {
                                if (mouse.button === Qt.RightButton) {
                                    root.closeAllPopups();
                                    root.dockSettingsOpen = !root.dockSettingsOpen;
                                }
                            }
                        }

                        Row {
                            id: dockContentRow
                            anchors.centerIn: parent
                            spacing: 14

                            Repeater {
                                model: root.dockItems

                                delegate: Item {
                                    id: appDelegate
                                    required property var modelData
                                    readonly property bool isRunning: Boolean(modelData.toplevel)
                                    readonly property bool isActive: Boolean(modelData.toplevel && modelData.toplevel.activated)
                                    readonly property bool isMinimized: Boolean(modelData.toplevel && modelData.toplevel.minimized)
                                    readonly property bool isLaunching: {
                                        const c = (modelData.appClass || "").toLowerCase();
                                        const e = (modelData.execCmd || "").toLowerCase();
                                        return Boolean((c && root.launchingApps[c]) || (e && root.launchingApps[e]));
                                    }
                                    width: root.dockIconSize + 10
                                    height: root.dockIconSize + 12

                                    SequentialAnimation {
                                        id: launchBounceAnim
                                        loops: Animation.Infinite
                                        running: appDelegate.isLaunching && !appDelegate.isRunning
                                        onStopped: iconTile.lampY = 0
                                        NumberAnimation { target: iconTile; property: "lampY"; to: -18; duration: 200; easing.type: Easing.OutQuad }
                                        NumberAnimation { target: iconTile; property: "lampY"; to: 0; duration: 280; easing.type: Easing.OutBounce }
                                        PauseAnimation { duration: 110 }
                                    }

                                    // Report dock icon geometry to Wayfire for squeezimize magic-lamp animation
                                    function syncMinimizeRect() {
                                        if (modelData.toplevel && bottomDockWindow.visible && bottomDockWindow.contentItem && width > 0 && height > 0) {
                                            const pt = appDelegate.mapToItem(bottomDockWindow.contentItem, 0, 0);
                                            modelData.toplevel.setRectangle(
                                                bottomDockWindow,
                                                Qt.rect(Math.round(pt.x), Math.round(pt.y), Math.round(width), Math.round(height))
                                            );
                                        }
                                    }

                                    Component.onCompleted: Qt.callLater(syncMinimizeRect)
                                    onXChanged: Qt.callLater(syncMinimizeRect)
                                    onYChanged: Qt.callLater(syncMinimizeRect)
                                    onWidthChanged: Qt.callLater(syncMinimizeRect)
                                    onHeightChanged: Qt.callLater(syncMinimizeRect)
                                    onIsRunningChanged: Qt.callLater(syncMinimizeRect)

                                    Rectangle {
                                        opacity: (appMouse.containsMouse && !root.dockPreviewOpen) ? 1 : 0
                                        visible: opacity > 0.01
                                        Behavior on opacity { NumberAnimation { duration: 120 } }
                                        anchors.bottom: parent.top
                                        anchors.bottomMargin: 12
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        width: Math.min(168, tooltipText.implicitWidth + 20)
                                        height: 26
                                        radius: 13
                                        color: root.themeSurfaceSolid
                                        border.width: 1
                                        border.color: root.themeRim
                                        z: 20

                                        Text {
                                            id: tooltipText
                                            anchors.centerIn: parent
                                            width: Math.min(148, implicitWidth)
                                            elide: Text.ElideRight
                                            horizontalAlignment: Text.AlignHCenter
                                            text: appDelegate.modelData.title
                                            font.family: root.uiFont
                                            font.pixelSize: 11
                                            font.weight: Font.Medium
                                            color: root.themeTextPrimary
                                        }
                                    }

                                    onIsMinimizedChanged: {
                                        if (isRunning) {
                                            if (isMinimized) genieAbsorbAnim.restart();
                                            else genieRestoreAnim.restart();
                                        }
                                    }

                                    SequentialAnimation {
                                        id: genieAbsorbAnim
                                        ParallelAnimation {
                                            NumberAnimation { target: iconTile; property: "lampY"; to: 5; duration: 140; easing.type: Easing.InCubic }
                                            NumberAnimation { target: iconTile; property: "lampScale"; to: 0.82; duration: 140; easing.type: Easing.InCubic }
                                        }
                                        ParallelAnimation {
                                            NumberAnimation { target: iconTile; property: "lampY"; to: 0; duration: 240; easing.type: Easing.OutBack; easing.overshoot: 1.4 }
                                            NumberAnimation { target: iconTile; property: "lampScale"; to: 1.0; duration: 240; easing.type: Easing.OutBack; easing.overshoot: 1.4 }
                                        }
                                    }

                                    SequentialAnimation {
                                        id: genieRestoreAnim
                                        ParallelAnimation {
                                            NumberAnimation { target: iconTile; property: "lampY"; to: -8; duration: 150; easing.type: Easing.OutCubic }
                                            NumberAnimation { target: iconTile; property: "lampScale"; to: 1.14; duration: 150; easing.type: Easing.OutCubic }
                                        }
                                        ParallelAnimation {
                                            NumberAnimation { target: iconTile; property: "lampY"; to: 0; duration: 220; easing.type: Easing.OutBounce }
                                            NumberAnimation { target: iconTile; property: "lampScale"; to: 1.0; duration: 220; easing.type: Easing.OutCubic }
                                        }
                                    }

                                    Item {
                                        id: iconTile
                                        property real lampY: 0
                                        property real dragX: 0
                                        property real hoverY: appMouse.dragging ? -8 : (appMouse.containsMouse ? (root.dockMagnify ? -7 : -3) : 0)
                                        Behavior on hoverY { NumberAnimation { duration: 190; easing.type: Easing.OutBack } }
                                        Behavior on dragX { enabled: !appMouse.dragging; NumberAnimation { duration: 220; easing.type: Easing.OutQuint } }
                                        property real lampScale: 1.0
                                        z: appMouse.dragging ? 40 : 1
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        anchors.top: parent.top
                                        anchors.topMargin: 2
                                        width: root.dockIconSize
                                        height: root.dockIconSize
                                        opacity: appMouse.dragging ? 0.92 : (appDelegate.isMinimized ? 0.62 : 1.0)
                                        scale: lampScale * (appMouse.dragging ? 1.26 : (appMouse.pressed ? 0.90 : (appMouse.containsMouse ? (root.dockMagnify ? 1.22 : 1.08) : 1.0)))
                                        transform: Translate { x: iconTile.dragX; y: iconTile.lampY + iconTile.hoverY }
                                        Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutBack } }

                                        // macOS-style dark/light squircle for fallback/system icons; transparent for pre-styled ArcadeCandy icons
                                        Rectangle {
                                            anchors.fill: parent
                                            radius: Math.round(root.dockIconSize * 0.24)
                                            readonly property bool hasArcadeTile: Boolean(appDelegate.modelData.iconPath && appDelegate.modelData.iconPath.indexOf("/ArcadeCandy/") !== -1)
                                            color: !hasArcadeTile
                                                ? (root.isDarkTheme ? "#121216" : "#FFFFFF")
                                                : (appMouse.containsMouse ? "#1EFFFFFF" : "transparent")
                                            border.width: !hasArcadeTile ? 1 : 0
                                            border.color: appDelegate.isActive ? root.themeAccent : (root.isDarkTheme ? "#28FFFFFF" : "#18000000")

                                            Image {
                                                id: dockImg
                                                anchors.centerIn: parent
                                                width: root.dockIconSize * 0.88
                                                height: root.dockIconSize * 0.88
                                                source: appDelegate.modelData.iconPath ? ("file://" + root.themedIconPath(appDelegate.modelData.iconPath)) : ""
                                                fillMode: Image.PreserveAspectFit
                                                smooth: true
                                                visible: status === Image.Ready
                                            }

                                            VectorIcon {
                                                anchors.centerIn: parent
                                                iconSize: root.dockIconSize * 0.56
                                                strokeColor: root.themeTextPrimary
                                                svgPath: root.fallbackSvgForApp(appDelegate.modelData.appClass, appDelegate.modelData.title)
                                                visible: dockImg.status !== Image.Ready
                                            }
                                        }
                                    }

                                    // Window count badge when multiple windows of the same app are open
                                    Rectangle {
                                        visible: root.dockShowBadge && appDelegate.modelData.toplevels && appDelegate.modelData.toplevels.length > 1
                                        anchors.top: iconTile.top
                                        anchors.right: iconTile.right
                                        anchors.topMargin: -3
                                        anchors.rightMargin: -4
                                        width: 17
                                        height: 17
                                        radius: 9
                                        color: root.themeAccent
                                        border.width: 1
                                        border.color: root.themeSurfaceSolid
                                        z: 45

                                        Text {
                                            anchors.centerIn: parent
                                            text: appDelegate.modelData.toplevels ? appDelegate.modelData.toplevels.length : ""
                                            color: "#FFFFFF"
                                            font.family: root.uiFont
                                            font.pixelSize: 10
                                            font.weight: Font.Bold
                                        }
                                    }

                                    Rectangle {
                                        visible: appDelegate.isRunning
                                        anchors.bottom: parent.bottom
                                        anchors.bottomMargin: 1
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        width: appDelegate.isActive ? 14 : 5
                                        height: 4
                                        radius: 2
                                        color: appDelegate.isActive ? root.themeAccent : root.themeTextMuted
                                        Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                                    }

                                    MouseArea {
                                        id: appMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                                        cursorShape: dragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                                        property real pressX: 0
                                        property bool dragging: false
                                        onEntered: {
                                            dockPreviewCloseTimer.stop();
                                            if (appDelegate.modelData.toplevels && appDelegate.modelData.toplevels.length > 0 && !root.dockMenuOpen && !root.dockSettingsOpen) {
                                                root.dockPreviewItem = appDelegate.modelData;
                                                root.dockPreviewOpen = true;
                                            }
                                        }
                                        onExited: {
                                            dockPreviewCloseTimer.restart();
                                        }
                                        onPressed: mouse => {
                                            pressX = mouse.x;
                                            dragging = false;
                                            iconTile.dragX = 0;
                                        }
                                        onPositionChanged: mouse => {
                                            if (!(mouse.buttons & Qt.LeftButton) || !appDelegate.modelData.isPinned) return;
                                            if (!dragging && Math.abs(mouse.x - pressX) > 10)
                                                dragging = true;
                                            if (!dragging) return;
                                            iconTile.dragX = Math.max(-24, Math.min(24, (mouse.x - pressX) * 0.45));
                                            const posInRow = appMouse.mapToItem(dockContentRow, mouse.x, 0).x;
                                            const slotW = root.dockIconSize + 10 + dockContentRow.spacing;
                                            const targetIdx = Math.max(0, Math.min(root.pinnedApps.length - 1, Math.floor(posInRow / slotW)));
                                            if (targetIdx !== appDelegate.modelData.pinnedIndex) {
                                                iconTile.dragX = 0;
                                                root.movePinnedApp(appDelegate.modelData.pinnedIndex, targetIdx - appDelegate.modelData.pinnedIndex);
                                            }
                                        }
                                        onReleased: {
                                            iconTile.dragX = 0;
                                        }
                                        onClicked: mouse => {
                                            if (dragging) {
                                                dragging = false;
                                                return;
                                            }
                                            if (mouse.button === Qt.RightButton) {
                                                root.dockMenuItem = appDelegate.modelData;
                                                root.dockMenuIndex = appDelegate.modelData.pinnedIndex;
                                                root.dockMenuOpen = true;
                                                return;
                                            }
                                            root.dockMenuOpen = false;
                                            if (!appDelegate.isRunning && appDelegate.modelData.execCmd) {
                                                root.markAppLaunching(appDelegate.modelData.appClass || appDelegate.modelData.execCmd);
                                            }
                                            root.handleDockClick(appDelegate.modelData);
                                        }
                                    }
                                }
                            }

                            // Subtle separator before Menu button
                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 1
                                height: root.dockIconSize * 0.7
                                color: root.themeRim
                            }

                            // SVG 2x2 Grid Menu Button
                            Item {
                                width: root.dockIconSize + 10
                                height: root.dockIconSize + 12

                                Rectangle {
                                    opacity: menuBtnMouse.containsMouse ? 1 : 0
                                    visible: opacity > 0.01
                                    Behavior on opacity { NumberAnimation { duration: 120 } }
                                    anchors.bottom: parent.top
                                    anchors.bottomMargin: 12
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: menuTipTxt.implicitWidth + 20
                                    height: 26
                                    radius: 13
                                    color: root.themeSurfaceSolid
                                    border.width: 1
                                    border.color: root.themeRim
                                    z: 20

                                    Text {
                                        id: menuTipTxt
                                        anchors.centerIn: parent
                                        text: "Applications"
                                        font.family: root.uiFont
                                        font.pixelSize: 11
                                        font.weight: Font.Medium
                                        color: root.themeTextPrimary
                                    }
                                }

                                Rectangle {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    anchors.top: parent.top
                                    anchors.topMargin: 2
                                    width: root.dockIconSize
                                    height: root.dockIconSize
                                    radius: 12
                                    color: root.appMenuOpen ? root.themeAccentSoft : (menuBtnMouse.containsMouse ? root.themePillBg : "#16FFFFFF")
                                    border.width: 1
                                    border.color: root.appMenuOpen ? root.themeAccent : root.themeRim
                                    scale: menuBtnMouse.pressed ? 0.92 : (menuBtnMouse.containsMouse ? 1.15 : 1.0)
                                    Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutQuint } }

                                    VectorIcon {
                                        anchors.centerIn: parent
                                        iconSize: root.dockIconSize * 0.54
                                        strokeColor: root.appMenuOpen ? root.themeAccent : root.themeTextPrimary
                                        svgPath: "M4 4 L10 4 L10 10 L4 10 Z M14 4 L20 4 L20 10 L14 10 Z M4 14 L10 14 L10 20 L4 20 Z M14 14 L20 14 L20 20 L14 20 Z"
                                    }
                                }

                                MouseArea {
                                    id: menuBtnMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.toggleLauncher()
                                }
                            }
                        }
                    }
                }
            }

            // 9. Dock Context Menu (Pin/Unpin, Move Left/Right, Quit)
            PanelWindow {
                visible: screenScope.isPrimary && root.dockMenuOpen && Boolean(root.dockMenuItem)
                screen: screenScope.modelData
                color: "transparent"
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
                exclusionMode: ExclusionMode.Ignore
                margins.bottom: root.dockIconSize + 48
                anchors { bottom: true }
                implicitWidth: 220
                implicitHeight: dockCtxCol.implicitHeight + 16

                Rectangle {
                    anchors.fill: parent
                    radius: 20
                    color: root.themeSurface
                    border.width: 1
                    border.color: root.themeRim
                    antialiasing: true
                    scale: root.dockMenuOpen ? 1.0 : 0.92
                    opacity: root.dockMenuOpen ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                    Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }

                    Column {
                        id: dockCtxCol
                        anchors.fill: parent
                        anchors.margins: 8
                        spacing: 3

                        Text {
                            width: parent.width
                            leftPadding: 10
                            rightPadding: 10
                            topPadding: 4
                            bottomPadding: 5
                            elide: Text.ElideRight
                            text: root.dockMenuItem ? root.dockMenuItem.title : ""
                            color: root.themeTextMuted
                            font.family: root.uiFont
                            font.pixelSize: 11
                            font.weight: Font.SemiBold
                        }

                        Rectangle {
                            width: parent.width
                            height: 1
                            color: root.themeRim
                        }

                        Repeater {
                            model: {
                                const it = root.dockMenuItem;
                                if (!it) return [];
                                const list = [];
                                list.push({ label: it.toplevel ? "Show Window" : "Open", action: "open", svg: "M5 12 L19 12 M13 6 L19 12 L13 18" });
                                if (it.isPinned) {
                                    if (it.pinnedIndex > 0)
                                        list.push({ label: "Move Left", action: "left", svg: "M15 18 L9 12 L15 6" });
                                    if (it.pinnedIndex >= 0 && it.pinnedIndex < root.pinnedApps.length - 1)
                                        list.push({ label: "Move Right", action: "right", svg: "M9 18 L15 12 L9 6" });
                                    list.push({ label: "Remove from Dock", action: "pin", svg: "M18 6 L6 18 M6 6 L18 18" });
                                } else {
                                    list.push({ label: "Keep in Dock", action: "pin", svg: "M12 5 L12 19 M5 12 L19 12" });
                                }
                                if (it.toplevel)
                                    list.push({ label: "Quit", action: "quit", danger: true, svg: "M18.36 6.64 A9 9 0 1 1 5.64 6.64 M12 2 L12 12" });
                                return list;
                            }

                            delegate: Rectangle {
                                required property var modelData
                                width: dockCtxCol.width
                                height: 34
                                radius: 11
                                color: ctxRowMouse.containsMouse ? (modelData.danger ? "#28FB7185" : root.themeAccentSoft) : "transparent"
                                Behavior on color { ColorAnimation { duration: 100 } }

                                Row {
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.left: parent.left
                                    anchors.leftMargin: 11
                                    spacing: 10

                                    VectorIcon {
                                        anchors.verticalCenter: parent.verticalCenter
                                        iconSize: 15
                                        strokeColor: modelData.danger ? "#FB7185" : root.themeTextPrimary
                                        svgPath: modelData.svg
                                    }

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: modelData.label
                                        color: modelData.danger ? "#FB7185" : root.themeTextPrimary
                                        font.family: root.uiFont
                                        font.pixelSize: 13
                                        font.weight: Font.Medium
                                    }
                                }

                                MouseArea {
                                    id: ctxRowMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        const act = modelData.action;
                                        const item = root.dockMenuItem;
                                        root.dockMenuOpen = false;
                                        if (act === "open") root.handleDockClick(item);
                                        else if (act === "left") root.movePinnedApp(item.pinnedIndex, -1);
                                        else if (act === "right") root.movePinnedApp(item.pinnedIndex, 1);
                                        else if (act === "pin") root.togglePinDockItem(item);
                                        else if (act === "quit" && item && item.toplevel) item.toplevel.close();
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // 9b. Dock Settings Card (2x3 visual tile grid, right-click on Dock background)
            PanelWindow {
                visible: screenScope.isPrimary && root.dockSettingsOpen
                screen: screenScope.modelData
                color: "transparent"
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
                exclusionMode: ExclusionMode.Ignore
                margins.bottom: root.dockIconSize + 48
                anchors { bottom: true }
                implicitWidth: 410
                implicitHeight: dockSetCol.implicitHeight + 32

                Rectangle {
                    anchors.fill: parent
                    radius: 22
                    color: root.themeSurface
                    border.width: 1
                    border.color: root.themeRim
                    antialiasing: true
                    scale: root.dockSettingsOpen ? 1.0 : 0.92
                    opacity: root.dockSettingsOpen ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                    Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }

                    MouseArea {
                        anchors.fill: parent
                        onPressed: mouse => mouse.accepted = true
                    }

                    Column {
                        id: dockSetCol
                        anchors.fill: parent
                        anchors.margins: 16
                        spacing: 12

                        Row {
                            width: parent.width

                            Text {
                                width: parent.width - 24
                                text: "Dock Settings"
                                color: root.themeTextPrimary
                                font.family: root.uiFont
                                font.pixelSize: 14
                                font.weight: Font.Bold
                            }

                            VectorIcon {
                                anchors.verticalCenter: parent.verticalCenter
                                iconSize: 14
                                strokeColor: root.themeTextMuted
                                svgPath: "M18 6 L6 18 M6 6 L18 18"
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.dockSettingsOpen = false
                                }
                            }
                        }

                        // 2x3 Visual Settings Grid (Alignment, Width, Visibility, Opacity, Floating, Badges)
                        Grid {
                            width: parent.width
                            columns: 3
                            columnSpacing: 10
                            rowSpacing: 10

                            Repeater {
                                model: [
                                    { title: "Alignment", val: root.dockAlign === "center" ? "Center" : (root.dockAlign === "left" ? "Left" : "Right"), key: "align", active: true },
                                    { title: "Width", val: root.dockWidthMode === "fit" ? "Fit Content" : "Fill Width", key: "width", active: root.dockWidthMode === "fill" },
                                    { title: "Visibility", val: root.dockVisibility === "always" ? "Always Visible" : "Dodge Apps", key: "vis", active: root.dockVisibility === "dodge" },
                                    { title: "Opacity", val: root.dockTranslucent ? "Translucent" : "Solid", key: "opacity", active: root.dockTranslucent },
                                    { title: "Floating", val: root.dockFloating ? "Floating" : "Docked", key: "float", active: root.dockFloating },
                                    { title: "Magnify", val: root.dockMagnify ? "Dynamic" : "Standard", key: "magnify", active: root.dockMagnify }
                                ]

                                delegate: Column {
                                    required property var modelData
                                    width: (dockSetCol.width - 20) / 3
                                    spacing: 5

                                    Text {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: modelData.title
                                        color: root.themeTextMuted
                                        font.family: root.uiFont
                                        font.pixelSize: 11
                                        font.weight: Font.SemiBold
                                    }

                                    Rectangle {
                                        width: parent.width
                                        height: 52
                                        radius: 12
                                        color: modelData.active ? root.themeAccentSoft : root.themePillBg
                                        border.width: 1
                                        border.color: modelData.active ? root.themeAccent : root.themeRim

                                        // Mini visual preview bar inside tile
                                        Rectangle {
                                            anchors.bottom: parent.bottom
                                            anchors.bottomMargin: modelData.key === "float" && root.dockFloating ? 8 : 3
                                            anchors.horizontalCenter: modelData.key === "align" && root.dockAlign !== "center" ? undefined : parent.horizontalCenter
                                            anchors.left: modelData.key === "align" && root.dockAlign === "left" ? parent.left : undefined
                                            anchors.right: modelData.key === "align" && root.dockAlign === "right" ? parent.right : undefined
                                            anchors.leftMargin: 8
                                            anchors.rightMargin: 8
                                            width: modelData.key === "width" && root.dockWidthMode === "fill" ? (parent.width - 16) : 52
                                            height: 11
                                            radius: 5
                                            color: modelData.active ? root.themeAccent : root.themeTextMuted
                                            opacity: modelData.key === "opacity" && root.dockTranslucent ? 0.65 : 1.0
                                        }

                                        Text {
                                            anchors.top: parent.top
                                            anchors.topMargin: 8
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            text: modelData.val
                                            color: root.themeTextPrimary
                                            font.family: root.uiFont
                                            font.pixelSize: 11
                                            font.weight: Font.SemiBold
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                const k = modelData.key;
                                                if (k === "align") root.dockAlign = root.dockAlign === "center" ? "left" : (root.dockAlign === "left" ? "right" : "center");
                                                else if (k === "width") root.dockWidthMode = root.dockWidthMode === "fit" ? "fill" : "fit";
                                                else if (k === "vis") root.dockVisibility = root.dockVisibility === "always" ? "dodge" : "always";
                                                else if (k === "opacity") root.dockTranslucent = !root.dockTranslucent;
                                                else if (k === "float") root.dockFloating = !root.dockFloating;
                                                else if (k === "magnify") root.dockMagnify = !root.dockMagnify;
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // Icon Size (- 48 +)
                        Row {
                            width: parent.width
                            spacing: 8

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - 124
                                text: "Dock Icon Size"
                                color: root.themeTextPrimary
                                font.family: root.uiFont
                                font.pixelSize: 12
                                font.weight: Font.Medium
                            }

                            Rectangle {
                                width: 32; height: 28; radius: 9
                                color: decM.containsMouse ? root.themePillHover : root.themePillBg
                                Text { anchors.centerIn: parent; text: "−"; color: root.themeTextPrimary; font.pixelSize: 14; font.weight: Font.Bold }
                                MouseArea { id: decM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.dockIconSize = Math.max(36, root.dockIconSize - 4) }
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 32
                                horizontalAlignment: Text.AlignHCenter
                                text: root.dockIconSize
                                color: root.themeTextPrimary
                                font.family: root.uiFont
                                font.pixelSize: 12
                                font.weight: Font.SemiBold
                            }

                            Rectangle {
                                width: 32; height: 28; radius: 9
                                color: incM.containsMouse ? root.themePillHover : root.themePillBg
                                Text { anchors.centerIn: parent; text: "+"; color: root.themeTextPrimary; font.pixelSize: 14; font.weight: Font.Bold }
                                MouseArea { id: incM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.dockIconSize = Math.min(68, root.dockIconSize + 4) }
                            }
                        }
                    }
                }
            }

            // 9c. Hover Window-Preview Switcher (shows all open windows of hovered dock app)
            Timer {
                id: dockPreviewCloseTimer
                interval: 240
                onTriggered: root.dockPreviewOpen = false
            }

            PanelWindow {
                visible: screenScope.isPrimary && root.dockPreviewOpen && Boolean(root.dockPreviewItem) && !root.dockMenuOpen && !root.dockSettingsOpen
                screen: screenScope.modelData
                color: "transparent"
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
                exclusionMode: ExclusionMode.Ignore
                margins.bottom: root.dockIconSize + 44
                anchors { bottom: true }
                implicitWidth: Math.min(820, Math.max(240, previewRow.implicitWidth + 24))
                implicitHeight: 112

                Rectangle {
                    anchors.fill: parent
                    radius: 18
                    color: root.themeSurface
                    border.width: 1
                    border.color: root.themeRim
                    antialiasing: true
                    scale: root.dockPreviewOpen ? 1.0 : 0.94
                    Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        onEntered: dockPreviewCloseTimer.stop()
                        onExited: dockPreviewCloseTimer.restart()
                    }

                    Row {
                        id: previewRow
                        anchors.centerIn: parent
                        spacing: 10

                        Repeater {
                            model: (root.dockPreviewItem && root.dockPreviewItem.toplevels) ? root.dockPreviewItem.toplevels : []

                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool isAct: Boolean(modelData && modelData.activated)
                                width: 176
                                height: 86
                                radius: 13
                                color: prevCardM.containsMouse ? root.themeAccentSoft : (isAct ? root.themePillHover : root.themePillBg)
                                border.width: 1
                                border.color: isAct ? root.themeAccent : root.themeRim

                                Column {
                                    anchors.fill: parent
                                    anchors.margins: 10
                                    spacing: 6

                                    Row {
                                        width: parent.width
                                        spacing: 8

                                        Image {
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: 22
                                            height: 22
                                            source: (root.dockPreviewItem && root.dockPreviewItem.iconPath) ? ("file://" + root.themedIconPath(root.dockPreviewItem.iconPath)) : ""
                                            fillMode: Image.PreserveAspectFit
                                            smooth: true
                                            visible: status === Image.Ready
                                        }

                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: parent.width - 48
                                            elide: Text.ElideRight
                                            text: root.dockPreviewItem ? root.dockPreviewItem.title : ""
                                            color: root.themeTextMuted
                                            font.family: root.uiFont
                                            font.pixelSize: 10
                                            font.weight: Font.SemiBold
                                        }

                                        Rectangle {
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: 18; height: 18; radius: 9
                                            color: prevCloseM.containsMouse ? "#44FB7185" : "transparent"
                                            VectorIcon {
                                                anchors.centerIn: parent
                                                iconSize: 10
                                                strokeColor: prevCloseM.containsMouse ? "#FB7185" : root.themeTextMuted
                                                svgPath: "M18 6 L6 18 M6 6 L18 18"
                                            }
                                            MouseArea {
                                                id: prevCloseM
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    if (modelData) modelData.close();
                                                }
                                            }
                                        }
                                    }

                                    Text {
                                        width: parent.width
                                        elide: Text.ElideRight
                                        maximumLineCount: 2
                                        wrapMode: Text.WordWrap
                                        text: modelData ? (modelData.title || "Window") : ""
                                        color: root.themeTextPrimary
                                        font.family: root.uiFont
                                        font.pixelSize: 12
                                        font.weight: Font.Medium
                                    }
                                }

                                MouseArea {
                                    id: prevCardM
                                    anchors.fill: parent
                                    z: -1
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onEntered: dockPreviewCloseTimer.stop()
                                    onClicked: {
                                        if (modelData) {
                                            modelData.minimized = false;
                                            modelData.activate();
                                        }
                                        root.dockPreviewOpen = false;
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // 10. Centered Error Modal Popup
            PanelWindow {
                visible: screenScope.isPrimary && root.errorModalOpen
                screen: screenScope.modelData
                color: "transparent"
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
                exclusionMode: ExclusionMode.Ignore
                anchors { top: true; bottom: true; left: true; right: true }

                Rectangle {
                    anchors.fill: parent
                    color: "#88000000"

                    MouseArea {
                        anchors.fill: parent
                        onClicked: root.errorModalOpen = false
                    }

                    Rectangle {
                        id: errModalCard
                        property bool copied: false
                        anchors.centerIn: parent
                        width: 320
                        height: errCol.implicitHeight + 36
                        radius: 28
                        color: root.themeSurface
                        border.width: 1
                        border.color: root.themeRim
                        antialiasing: true
                        scale: root.errorModalOpen ? 1.0 : 0.92
                        Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }

                        MouseArea {
                            anchors.fill: parent
                            onPressed: mouse => mouse.accepted = true
                        }

                        Column {
                            id: errCol
                            anchors.fill: parent
                            anchors.margins: 18
                            spacing: 10

                            Item {
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: 42
                                height: 42
                                readonly property color badgeColor: root.errorModalType === "warning" ? "#F59E0B" : (root.errorModalType === "info" ? "#38BDF8" : (root.errorModalType === "success" ? "#34D399" : "#FB7185"))
                                readonly property color badgeBg: root.errorModalType === "warning" ? "#26F59E0B" : (root.errorModalType === "info" ? "#2638BDF8" : (root.errorModalType === "success" ? "#2634D399" : "#26FB7185"))

                                Rectangle {
                                    anchors.fill: parent
                                    radius: 21
                                    color: parent.badgeBg
                                    border.width: 1
                                    border.color: Qt.rgba(parent.badgeColor.r, parent.badgeColor.g, parent.badgeColor.b, 0.35)

                                    VectorIcon {
                                        anchors.centerIn: parent
                                        iconSize: 21
                                        strokeColor: parent.parent.badgeColor
                                        svgPath: root.errorModalType === "info"
                                            ? "M12 16 L12 12 M12 8 L12.01 8 M22 12 A10 10 0 1 1 2 12 A10 10 0 1 1 22 12 Z"
                                            : (root.errorModalType === "success"
                                                ? "M20 6 L9 17 L4 12"
                                                : (root.errorModalType === "warning"
                                                    ? "M12 9 L12 13 M12 17 L12.01 17 M10.29 3.86 L1.82 18 A2 2 0 0 0 3.53 21 L20.47 21 A2 2 0 0 0 22.18 18 L13.71 3.86 A2 2 0 0 0 10.29 3.86 Z"
                                                    : "M15 9 L9 15 M9 9 L15 15 M22 12 A10 10 0 1 1 2 12 A10 10 0 1 1 22 12 Z"))
                                    }
                                }
                            }

                            Text {
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                                wrapMode: Text.Wrap
                                text: root.errorModalTitle
                                color: root.themeTextPrimary
                                font.family: root.uiFont
                                font.pixelSize: 15
                                font.weight: Font.Bold
                            }

                            Text {
                                id: errMsgText
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                                wrapMode: Text.Wrap
                                maximumLineCount: 8
                                elide: Text.ElideRight
                                text: root.errorModalMessage
                                color: root.themeTextMuted
                                font.family: root.uiFont
                                font.pixelSize: 12
                            }

                            Item { width: 1; height: 4 }

                            Row {
                                width: parent.width
                                spacing: 10

                                Rectangle {
                                    width: (parent.width - 10) / 2
                                    height: 38
                                    radius: 19
                                    color: errCopyMouse.containsMouse ? root.themePillHover : root.themePillBg

                                    Text {
                                        anchors.centerIn: parent
                                        text: errModalCard.copied ? "Copied" : "Copy Details"
                                        color: root.themeTextPrimary
                                        font.family: root.uiFont
                                        font.pixelSize: 13
                                        font.weight: Font.SemiBold
                                    }

                                    MouseArea {
                                        id: errCopyMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            const esc = (root.errorModalMessage || "").replace(/'/g, "'\\''");
                                            Quickshell.execDetached(["sh", "-c", "printf '%s' '" + esc + "' | wl-copy 2>/dev/null || true"]);
                                            errModalCard.copied = true;
                                            copyResetTimer.restart();
                                        }
                                    }

                                    Timer {
                                        id: copyResetTimer
                                        interval: 1500
                                        onTriggered: errModalCard.copied = false
                                    }
                                }

                                Rectangle {
                                    width: (parent.width - 10) / 2
                                    height: 38
                                    radius: 19
                                    color: errOkMouse.containsMouse ? root.themeAccent : root.themeAccentSoft

                                    Text {
                                        anchors.centerIn: parent
                                        text: "OK"
                                        color: root.themeTextPrimary
                                        font.family: root.uiFont
                                        font.pixelSize: 13
                                        font.weight: Font.SemiBold
                                    }

                                    MouseArea {
                                        id: errOkMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.errorModalOpen = false
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // 11. Centered iOS-Style Input Prompt Modal (New Folder / Rename)
            PanelWindow {
                visible: screenScope.isPrimary && root.promptModalOpen
                screen: screenScope.modelData
                color: "transparent"
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.keyboardFocus: root.promptModalOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
                exclusionMode: ExclusionMode.Ignore
                anchors { top: true; bottom: true; left: true; right: true }

                onVisibleChanged: {
                    if (visible) {
                        promptInput.text = root.promptModalValue;
                        promptInput.forceActiveFocus();
                        promptInput.selectAll();
                    }
                }

                Rectangle {
                    anchors.fill: parent
                    color: "#88000000"

                    MouseArea {
                        anchors.fill: parent
                        onClicked: root.promptModalOpen = false
                    }

                    Rectangle {
                        anchors.centerIn: parent
                        width: (root.promptModalMode === "new_folder" || root.promptModalMode === "customize_folder") ? 390 : 330
                        height: promptCol.implicitHeight + 36
                        radius: 24
                        color: root.themeSurface
                        border.width: 1
                        border.color: root.themeRim
                        antialiasing: true
                        scale: root.promptModalOpen ? 1.0 : 0.92
                        Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }
                        Behavior on height { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                        MouseArea {
                            anchors.fill: parent
                            onPressed: mouse => mouse.accepted = true
                        }

                        Column {
                            id: promptCol
                            anchors.fill: parent
                            anchors.margins: 18
                            spacing: 12

                            Text {
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                                text: root.promptModalTitle
                                color: root.themeTextPrimary
                                font.family: root.uiFont
                                font.pixelSize: 15
                                font.weight: Font.Bold
                            }

                            Row {
                                visible: root.promptModalMode !== "customize_folder"
                                width: parent.width
                                spacing: 12

                                Image {
                                    visible: root.promptModalMode === "new_folder"
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 44
                                    height: 44
                                    source: "file://" + root.promptModalIcon
                                    fillMode: Image.PreserveAspectFit
                                    smooth: true
                                }

                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: root.promptModalMode === "new_folder" ? (parent.width - 56) : parent.width
                                    height: 38
                                    radius: 12
                                    color: root.themePillBg
                                    border.width: 1
                                    border.color: promptInput.activeFocus ? root.themeAccent : root.themeRim

                                    TextInput {
                                        id: promptInput
                                        anchors.fill: parent
                                        anchors.leftMargin: 12
                                        anchors.rightMargin: 12
                                        verticalAlignment: TextInput.AlignVCenter
                                        color: root.themeTextPrimary
                                        selectionColor: root.themeAccentSoft
                                        font.family: root.uiFont
                                        font.pixelSize: 13
                                        clip: true

                                        function submitPrompt() {
                                            const val = promptInput.text.trim();
                                            const iconEsc = (root.promptModalIcon || "/usr/share/icons/ArcadeCandy/folders/blue.png").replace(/'/g, "'\\''");
                                            if (root.promptModalMode === "customize_folder" && root.promptModalTargetPath) {
                                                const dirEsc = root.promptModalTargetPath.replace(/'/g, "'\\''");
                                                Quickshell.execDetached(["sh", "-c", "printf '[Desktop Entry]\\nIcon=%s\\n' '" + iconEsc + "' > '" + dirEsc + "/.directory'"]);
                                            } else {
                                                if (!val || val.indexOf("/") !== -1) return;
                                                const lowVal = val.toLowerCase();
                                                const list = root.desktopEntries || [];
                                                for (let i = 0; i < list.length; i++) {
                                                    const e = list[i];
                                                    if (root.promptModalMode === "rename" && e.path === root.promptModalTargetPath) continue;
                                                    const base = (e.path.split("/").pop() || "").toLowerCase();
                                                    if (base === lowVal || (e.label || "").toLowerCase() === lowVal) {
                                                        root.promptModalOpen = false;
                                                        root.showModal("warning", "Name Already Exists", "An item named \"" + val + "\" already exists on the Desktop. Please choose a different name.");
                                                        return;
                                                    }
                                                }
                                                const escVal = val.replace(/'/g, "'\\''");
                                                if (root.promptModalMode === "new_folder") {
                                                    Quickshell.execDetached(["sh", "-c", "mkdir -p \"$HOME/Desktop/" + escVal + "\" && printf '[Desktop Entry]\\nIcon=%s\\n' '" + iconEsc + "' > \"$HOME/Desktop/" + escVal + "/.directory\""]);
                                                } else if (root.promptModalMode === "rename" && root.promptModalTargetPath) {
                                                    const oldEsc = root.promptModalTargetPath.replace(/'/g, "'\\''");
                                                    Quickshell.execDetached(["sh", "-c", "p='" + oldEsc + "'; d=$(dirname \"$p\"); mv \"$p\" \"$d/" + escVal + "\""]);
                                                }
                                            }
                                            root.promptModalOpen = false;
                                            promptRefreshTimer.restart();
                                        }

                                        Keys.onReturnPressed: submitPrompt()
                                        Keys.onEnterPressed: submitPrompt()
                                        Keys.onEscapePressed: root.promptModalOpen = false
                                    }
                                }
                            }

                            // Collapsible "Choose custom icon or color" toggle (matching KDE/desktop dialog)
                            Rectangle {
                                visible: root.promptModalMode === "new_folder"
                                width: parent.width
                                height: 28
                                radius: 8
                                color: togglePickM.containsMouse ? root.themePillBg : "transparent"

                                Row {
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.left: parent.left
                                    anchors.leftMargin: 4
                                    spacing: 6

                                    VectorIcon {
                                        anchors.verticalCenter: parent.verticalCenter
                                        iconSize: 12
                                        strokeColor: root.themeTextMuted
                                        svgPath: root.promptFolderPickerExpanded ? "M6 9 L12 15 L18 9" : "M9 6 L15 12 L9 18"
                                    }

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: "Choose custom icon or color"
                                        color: root.themeTextPrimary
                                        font.family: root.uiFont
                                        font.pixelSize: 12
                                        font.weight: Font.Medium
                                    }
                                }

                                MouseArea {
                                    id: togglePickM
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.promptFolderPickerExpanded = !root.promptFolderPickerExpanded
                                }
                            }

                            // Folder Color & Style Picker Grid (KDE .directory standard)
                            Grid {
                                visible: (root.promptModalMode === "new_folder" && root.promptFolderPickerExpanded) || root.promptModalMode === "customize_folder"
                                anchors.horizontalCenter: parent.horizontalCenter
                                columns: 6
                                spacing: 8

                                Repeater {
                                    model: [
                                        "blue.png", "green.png", "important.png", "blue-code.png", "green-code.png", "blue-games.png",
                                        "green-games.png", "blue-music.png", "green-music.png", "blue-photos.png", "green-photos.png", "blue-downloads.png",
                                        "green-downloads.png", "blue-github.png", "green-github.png", "blue-home.png", "green-home.png", "blue-arch.png"
                                    ]

                                    delegate: Rectangle {
                                        required property string modelData
                                        readonly property string fullPath: "/usr/share/icons/ArcadeCandy/folders/" + modelData
                                        readonly property bool isPicked: root.promptModalIcon === fullPath
                                        width: 44
                                        height: 44
                                        radius: 12
                                        color: isPicked ? root.themeAccentSoft : (fPickM.containsMouse ? root.themePillHover : root.themePillBg)
                                        border.width: isPicked ? 2 : 1
                                        border.color: isPicked ? root.themeAccent : root.themeRim

                                        Image {
                                            anchors.centerIn: parent
                                            width: 30
                                            height: 30
                                            source: "file://" + parent.fullPath
                                            fillMode: Image.PreserveAspectFit
                                            smooth: true
                                        }

                                        MouseArea {
                                            id: fPickM
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.promptModalIcon = parent.fullPath
                                        }
                                    }
                                }
                            }

                            Row {
                                width: parent.width
                                spacing: 10

                                Rectangle {
                                    width: (parent.width - 10) / 2
                                    height: 38
                                    radius: 19
                                    color: pCancelM.containsMouse ? root.themePillHover : root.themePillBg

                                    Text {
                                        anchors.centerIn: parent
                                        text: "Cancel"
                                        color: root.themeTextPrimary
                                        font.family: root.uiFont
                                        font.pixelSize: 13
                                        font.weight: Font.SemiBold
                                    }

                                    MouseArea {
                                        id: pCancelM
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.promptModalOpen = false
                                    }
                                }

                                Rectangle {
                                    width: (parent.width - 10) / 2
                                    height: 38
                                    radius: 19
                                    color: pSaveM.containsMouse ? root.themeAccent : root.themeAccentSoft

                                    Text {
                                        anchors.centerIn: parent
                                        text: root.promptModalMode === "rename" ? "Rename" : (root.promptModalMode === "customize_folder" ? "Apply" : "Create")
                                        color: root.themeTextPrimary
                                        font.family: root.uiFont
                                        font.pixelSize: 13
                                        font.weight: Font.SemiBold
                                    }

                                    MouseArea {
                                        id: pSaveM
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: promptInput.submitPrompt()
                                    }
                                }
                            }
                        }
                    }
                }

                Timer {
                    id: promptRefreshTimer
                    interval: 220
                    onTriggered: if (!desktopEntriesProc.running) desktopEntriesProc.running = true
                }
            }

            // 12. Centered iOS-Style Trash Confirmation Modal
            PanelWindow {
                visible: screenScope.isPrimary && root.confirmModalOpen
                screen: screenScope.modelData
                color: "transparent"
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
                exclusionMode: ExclusionMode.Ignore
                anchors { top: true; bottom: true; left: true; right: true }

                Rectangle {
                    anchors.fill: parent
                    color: "#88000000"

                    MouseArea {
                        anchors.fill: parent
                        onClicked: root.confirmModalOpen = false
                    }

                    Rectangle {
                        anchors.centerIn: parent
                        width: 320
                        height: confirmCol.implicitHeight + 36
                        radius: 28
                        color: root.themeSurface
                        border.width: 1
                        border.color: root.themeRim
                        antialiasing: true
                        scale: root.confirmModalOpen ? 1.0 : 0.92
                        Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }

                        MouseArea {
                            anchors.fill: parent
                            onPressed: mouse => mouse.accepted = true
                        }

                        Column {
                            id: confirmCol
                            anchors.fill: parent
                            anchors.margins: 18
                            spacing: 10

                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: 42
                                height: 42
                                radius: 21
                                color: "#26FB7185"
                                border.width: 1
                                border.color: "#55FB7185"

                                VectorIcon {
                                    anchors.centerIn: parent
                                    iconSize: 20
                                    strokeColor: "#FB7185"
                                    svgPath: "M3 6 L21 6 M8 6 L8 4 L16 4 L16 6 M19 6 L18 20 L6 20 L5 6"
                                }
                            }

                            Text {
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                                wrapMode: Text.Wrap
                                text: root.confirmModalTitle
                                color: root.themeTextPrimary
                                font.family: root.uiFont
                                font.pixelSize: 15
                                font.weight: Font.Bold
                            }

                            Text {
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                                wrapMode: Text.Wrap
                                text: root.confirmModalMessage
                                color: root.themeTextMuted
                                font.family: root.uiFont
                                font.pixelSize: 12
                            }

                            Item { width: 1; height: 4 }

                            Row {
                                width: parent.width
                                spacing: 10

                                Rectangle {
                                    width: (parent.width - 10) / 2
                                    height: 38
                                    radius: 19
                                    color: cCancelM.containsMouse ? root.themePillHover : root.themePillBg

                                    Text {
                                        anchors.centerIn: parent
                                        text: "Cancel"
                                        color: root.themeTextPrimary
                                        font.family: root.uiFont
                                        font.pixelSize: 13
                                        font.weight: Font.SemiBold
                                    }

                                    MouseArea {
                                        id: cCancelM
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.confirmModalOpen = false
                                    }
                                }

                                Rectangle {
                                    width: (parent.width - 10) / 2
                                    height: 38
                                    radius: 19
                                    color: cTrashM.containsMouse ? "#E11D48" : "#44FB7185"

                                    Text {
                                        anchors.centerIn: parent
                                        text: "Move to Trash"
                                        color: cTrashM.containsMouse ? "#FFFFFF" : "#FB7185"
                                        font.family: root.uiFont
                                        font.pixelSize: 13
                                        font.weight: Font.SemiBold
                                    }

                                    MouseArea {
                                        id: cTrashM
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            const targets = (root.confirmModalTargets && root.confirmModalTargets.length > 0)
                                                ? root.confirmModalTargets
                                                : (root.confirmModalTargetPath ? [root.confirmModalTargetPath] : []);
                                            root.confirmModalOpen = false;
                                            if (targets.length === 0) return;
                                            for (let i = 0; i < targets.length; i++) {
                                                const esc = targets[i].replace(/'/g, "'\\''");
                                                Quickshell.execDetached(["sh", "-c", "gio trash '" + esc + "' 2>/dev/null || (mkdir -p \"$HOME/.local/share/Trash/files\" && mv '" + esc + "' \"$HOME/.local/share/Trash/files/\")"]);
                                            }
                                            root.selectedDesktopPaths = [];
                                            root.selectedDesktopPath = "";
                                            desktopRefreshDelay.restart();
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
            // 13. Centered iOS-Style Folder / Item Properties Modal
            PanelWindow {
                visible: screenScope.isPrimary && root.propsModalOpen
                screen: screenScope.modelData
                color: "transparent"
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
                exclusionMode: ExclusionMode.Ignore
                anchors { top: true; bottom: true; left: true; right: true }

                Rectangle {
                    anchors.fill: parent
                    color: "#88000000"

                    MouseArea {
                        anchors.fill: parent
                        onClicked: root.propsModalOpen = false
                    }

                    Rectangle {
                        anchors.centerIn: parent
                        width: 360
                        height: propsCol.implicitHeight + 36
                        radius: 26
                        color: root.themeSurface
                        border.width: 1
                        border.color: root.themeRim
                        antialiasing: true
                        scale: root.propsModalOpen ? 1.0 : 0.92
                        Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }

                        MouseArea {
                            anchors.fill: parent
                            onPressed: mouse => mouse.accepted = true
                        }

                        Column {
                            id: propsCol
                            anchors.fill: parent
                            anchors.margins: 18
                            spacing: 12

                            Row {
                                width: parent.width
                                spacing: 12

                                Image {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 44
                                    height: 44
                                    source: root.propsModalData.iconPath ? ("file://" + root.themedIconPath(root.propsModalData.iconPath)) : ""
                                    fillMode: Image.PreserveAspectFit
                                    smooth: true
                                    visible: status === Image.Ready
                                }

                                Column {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width - 56
                                    spacing: 2

                                    Text {
                                        width: parent.width
                                        elide: Text.ElideRight
                                        text: root.propsModalData.label || ""
                                        color: root.themeTextPrimary
                                        font.family: root.uiFont
                                        font.pixelSize: 15
                                        font.weight: Font.Bold
                                    }

                                    Text {
                                        width: parent.width
                                        text: root.propsModalData.kind === "dir" ? "Folder • ~/Desktop" : "Item • ~/Desktop"
                                        color: root.themeTextMuted
                                        font.family: root.uiFont
                                        font.pixelSize: 11
                                    }
                                }
                            }

                            Rectangle { width: parent.width; height: 1; color: root.themeRim }

                            Repeater {
                                model: [
                                    { k: "Size", v: root.propsModalData.sizeStr || "—" },
                                    { k: "Contents", v: root.propsModalData.contentsStr || "—" },
                                    { k: "Modified", v: root.propsModalData.modifiedStr || "—" },
                                    { k: "File System", v: root.propsModalData.fsType || "—" },
                                    { k: "Storage", v: root.propsModalData.freeStr || "—" }
                                ]
                                delegate: Row {
                                    required property var modelData
                                    width: propsCol.width
                                    spacing: 8

                                    Text {
                                        width: 86
                                        text: modelData.k
                                        color: root.themeTextMuted
                                        font.family: root.uiFont
                                        font.pixelSize: 12
                                        font.weight: Font.Medium
                                    }

                                    Text {
                                        width: parent.width - 94
                                        elide: Text.ElideRight
                                        text: modelData.v
                                        color: root.themeTextPrimary
                                        font.family: root.uiFont
                                        font.pixelSize: 12
                                    }
                                }
                            }

                            Rectangle {
                                width: parent.width
                                height: 6
                                radius: 3
                                color: root.themePillBg

                                Rectangle {
                                    width: parent.width * Math.max(0, Math.min(1, (root.propsModalData.usedPct || 0) / 100))
                                    height: parent.height
                                    radius: 3
                                    color: root.themeAccent
                                }
                            }

                            Rectangle {
                                width: parent.width
                                height: 38
                                radius: 19
                                color: propsOkM.containsMouse ? root.themeAccent : root.themeAccentSoft

                                Text {
                                    anchors.centerIn: parent
                                    text: "Done"
                                    color: root.themeTextPrimary
                                    font.family: root.uiFont
                                    font.pixelSize: 13
                                    font.weight: Font.SemiBold
                                }

                                MouseArea {
                                    id: propsOkM
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.propsModalOpen = false
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
