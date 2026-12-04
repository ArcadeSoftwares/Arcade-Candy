# Arcade Candy

**Arcade Candy** is the custom Wayland desktop environment for **Arcade OS**, combining a **Wayfire** stacking compositor with **Quickshell** (`wlr-layer-shell`, `ext-session-lock-v1`, `wlr-foreign-toplevel-management-v1`), a **Hyprland + greetd** login greeter, and a lightweight sunset-mahogany Liquid Glass design built to run smoothly on 2 GB RAM hardware.

> **New session / AI assistant?** Read [PROGRESS.md](PROGRESS.md) first for the full architecture, solved gotchas, and milestone status.

## Features

- **Wayfire Desktop Session (`arcade-compositor`):**
  - Stacking/floating windows with dock-targeted Magic Lamp (`squeezimize`) minimize/restore animations and `zoom` open/close transitions (`400ms`).
  - Thin `8px` outer screen frame with `18px` concave `Shape` corner fillets and a `3px` maximized-window gap so the wallpaper remains visible around all edges.
  - Rounded `14px` maximized window corners for GTK3/GTK4 (`gtk.css` + `overflow: hidden`) and Firefox (`widget.gtk.rounded-bottom-corners.enabled`).
- **32 px macOS/KDE-Style Top Bar & Liquid-Edge Drawers:**
  - **Left:** Plymouth white logo System Menu (`Lock Screen`, `Change Session`, `Install Arcade OS` on live boot, `Restart`, `Shut Down`) + clean bold active application name.
  - **Center:** Clock (`h:mm AP`), expanding on hover to `ddd, MMM d · h:mm AP` and toggling the liquid-edge CPU/RAM Circular Gauges & MPRIS Media HUD on click.
  - **Right:** Status cluster (Notifications, Wi-Fi, Bluetooth, laptop Battery `%`), toggling the liquid-edge Control Center (Wi-Fi network list & toggle, Bluetooth toggle, vertical Sound & Brightness pill sliders).
- **Floating Dock & Caelestia-Style Bottom-Edge Launcher:**
  - Pinned **Terminal** (`kgx`), **Browser** (`firefox`), and **Files** (`nautilus`) plus running/minimized Wayland windows (`ToplevelManager` + `setRectangle`), scroll-wheel icon resize (`30px`–`56px`), launch bounce animation, and `2×2` SVG Menu trigger.
  - Bottom-edge liquid launcher (`Super + Space`) with dynamic animated height, app filtering, keyboard navigation (`Up`/`Down`/`Return`/`Escape`), and `>` command mode.
- **Session Lockscreen (`lock/shell.qml`):**
  - Activated via `qs ipc -p /etc/arcade-candy/lock/shell.qml call arcade-lock activate` (`Super + L` / `Super + M` / System Menu) with `ARCADE_LOCK_NOW=1` fallback, PAM unlock, soft-faded MPRIS media card with 3-layer animated music waves, and right-edge `Change Session` / `Restart` / `Power Off` bookmark tab.
- **Login Greeter (`arcade-greeter`):**
  - `greetd` + Hyprland + Quickshell greeter with liquid-edge outer border, status dock, dynamic `.desktop` session selector, user picker, and zero-black-flash transition.

## Folder Structure

```text
Arcade-Candy/
├── LICENSE
├── PROGRESS.md                     # AI session handoff, solved rules, and milestone tracker
├── README.md
├── assets/
│   └── wallpapers/                 # Local wallpaper asset placeholder (4K PNG lives in Arcade-OS)
├── docs/
│   ├── architecture.md             # Compositor, shell, greeter, IPC, and Wayland protocols
│   ├── design-system.md            # Color tokens, geometry, typography, motion, 2 GB RAM budget
│   ├── integration.md              # Packaging & publishing to Arcade-OS/local-repo (arcade-local)
│   └── keybinds.md                 # Keyboard shortcuts, mouse gestures, and '>' launcher commands
├── packages/
│   ├── arcade-compositor/          # Wayfire session, desktop UI, lockscreen, GTK/Firefox overrides
│   │   ├── PKGBUILD
│   │   ├── arcade-session
│   │   ├── arcade.desktop
│   │   └── etc/
│   │       ├── arcade-candy/
│   │       │   ├── desktop/shell.qml
│   │       │   └── lock/shell.qml
│   │       ├── firefox/arcade-candy.js
│   │       ├── pam.d/arcade-lock
│   │       └── xdg/
│   │           ├── gtk-3.0/gtk.css
│   │           ├── gtk-4.0/gtk.css
│   │           ├── hypr/hyprland.lua
│   │           └── wayfire/wayfire.ini
│   └── arcade-greeter/             # greetd + Hyprland + Quickshell login greeter
│       ├── PKGBUILD
│       ├── arcade-candy.conf
│       ├── arcade-greeter-session
│       └── etc/greetd/
│           ├── config.toml
│           ├── hypr-greeter.lua
│           └── shell.qml
└── scripts/
    ├── dev.sh                      # Automation CLI: build | test | hotreload | iso | status
    ├── build-repo.sh               # Standalone pacman repo builder
    └── test-nested.sh              # Nested Wayfire / Hyprland test launcher
```

## Quick Start

```bash
# Build packages and hot-reload into ../Arcade-OS ISO (~60s)
./scripts/dev.sh hotreload

# Build packages only into ../Arcade-OS/local-repo
./scripts/dev.sh build

# Build full clean ISO
./scripts/dev.sh iso

# Test nested session locally (Wayfire or Hyprland)
./scripts/dev.sh test

# Show git status and built packages
./scripts/dev.sh status
```

## Documentation

- [Architecture](docs/architecture.md)
- [Liquid Glass Design System](docs/design-system.md)
- [Arcade-OS Integration Guide](docs/integration.md)
- [Keybinds & Launcher Commands](docs/keybinds.md)
