-- Arcade Candy — Hyprland 0.57+ Lua Configuration

hl.monitor({
    output   = "",
    mode     = "preferred",
    position = "auto",
    scale    = "auto",
})

-- Environment
hl.env("XDG_CURRENT_DESKTOP", "Hyprland")
hl.env("XDG_SESSION_TYPE", "wayland")
hl.env("XDG_SESSION_DESKTOP", "Hyprland")
hl.env("QT_QPA_PLATFORM", "wayland")
hl.env("MOZ_ENABLE_WAYLAND", "1")
hl.env("HYPRCURSOR_THEME", "Adwaita")
hl.env("HYPRCURSOR_SIZE", "24")
hl.env("XCURSOR_THEME", "Adwaita")
hl.env("XCURSOR_SIZE", "24")

-- Startup
hl.on("hyprland.start", function()
    hl.exec_cmd("dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP")
    hl.exec_cmd("hyprctl setcursor Adwaita 24")
    hl.exec_cmd("gsettings set org.gnome.desktop.wm.preferences button-layout ':minimize,maximize,close'")
    hl.exec_cmd("swaybg -i /usr/share/wallpapers/Arcade/contents/images/3840x2160.png -m fill")
    hl.exec_cmd("quickshell -p /etc/arcade-candy/desktop/shell.qml")
    hl.exec_cmd("quickshell -p /etc/arcade-candy/lock/shell.qml")
    hl.exec_cmd("kgx")
    hl.exec_cmd("bash -c 'if [ -d /run/archiso ]; then sudo --preserve-env=WAYLAND_DISPLAY,XDG_RUNTIME_DIR,QT_QPA_PLATFORM /usr/bin/calamares; fi'")
end)

-- Look & Feel (Liquid Glass)
hl.config({
    general = {
        gaps_in                = 6,
        gaps_out               = 10,
        border_size            = 1,
        resize_on_border       = true,
        extend_border_grab_area = 15,
        hover_icon_on_border   = true,
        col = {
            active_border   = "rgba(00e5ffaa)",
            inactive_border = "rgba(ffffff24)",
        },
        layout = "dwindle",
    },

    decoration = {
        rounding         = 14,
        active_opacity   = 1.0,
        inactive_opacity = 0.96,

        blur = {
            enabled           = true,
            size              = 8,
            passes            = 3,
            vibrancy          = 0.20,
            new_optimizations = true,
        },

        shadow = {
            enabled      = true,
            range        = 20,
            render_power = 3,
            color        = 0x66000000,
        },
    },

    animations = {
        enabled = true,
    },

    dwindle = {
        preserve_split = true,
    },

    misc = {
        force_default_wallpaper  = 0,
        disable_hyprland_logo    = true,
        disable_splash_rendering = true,
    },

    input = {
        kb_layout    = "us",
        follow_mouse = 1,
        touchpad = {
            natural_scroll = true,
        },
    },
})

-- Curves & Animations
hl.curve("candy", { type = "bezier", points = { {0.22, 1.0}, {0.36, 1.0} } })
hl.animation({ leaf = "global",     enabled = true, speed = 4, bezier = "candy" })
hl.animation({ leaf = "windows",    enabled = true, speed = 4, bezier = "candy", style = "slide" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 3, bezier = "candy", style = "popin 85%" })
hl.animation({ leaf = "fade",       enabled = true, speed = 4, bezier = "candy" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 4, bezier = "candy", style = "slide" })

-- Keybinds
local mainMod = "SUPER"

hl.bind(mainMod .. " + Return", hl.dsp.exec_cmd("kgx"))
hl.bind(mainMod .. " + space",  hl.dsp.exec_cmd("qs ipc -p /etc/arcade-candy/desktop/shell.qml call arcade-launcher toggle"))
hl.bind(mainMod .. " + I",      hl.dsp.exec_cmd("sudo --preserve-env=WAYLAND_DISPLAY,XDG_RUNTIME_DIR,QT_QPA_PLATFORM /usr/bin/calamares"))
hl.bind(mainMod .. " + Q",      hl.dsp.window.close())
hl.bind(mainMod .. " + F",      hl.dsp.window.fullscreen({ mode = 0 }))
hl.bind(mainMod .. " + V",      hl.dsp.window.float({ action = "toggle" }))
hl.bind(mainMod .. " + H",      hl.dsp.exec_cmd("hyprctl dispatch movetoworkspacesilent special:minimized"))
hl.bind(mainMod .. " + M",      hl.dsp.exec_cmd("sh -c 'qs ipc -p /etc/arcade-candy/lock/shell.qml call arcade-lock activate >/dev/null 2>&1 || ARCADE_LOCK_NOW=1 quickshell -p /etc/arcade-candy/lock/shell.qml >/dev/null 2>&1 &'"))
hl.bind(mainMod .. " + L",      hl.dsp.exec_cmd("sh -c 'qs ipc -p /etc/arcade-candy/lock/shell.qml call arcade-lock activate >/dev/null 2>&1 || ARCADE_LOCK_NOW=1 quickshell -p /etc/arcade-candy/lock/shell.qml >/dev/null 2>&1 &'"))

hl.bind(mainMod .. " + left",  hl.dsp.focus({ direction = "left" }))
hl.bind(mainMod .. " + right", hl.dsp.focus({ direction = "right" }))
hl.bind(mainMod .. " + up",    hl.dsp.focus({ direction = "up" }))
hl.bind(mainMod .. " + down",  hl.dsp.focus({ direction = "down" }))

for i = 1, 5 do
    hl.bind(mainMod .. " + " .. i,         hl.dsp.focus({ workspace = i }))
    hl.bind(mainMod .. " + SHIFT + " .. i, hl.dsp.window.move({ workspace = i }))
end

hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(),   { mouse = true })
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })
