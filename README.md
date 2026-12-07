<div align="center">

<img src="docs/assets/arcade-candy-logo.png" alt="Arcade Candy Logo" width="140" />

# Arcade Candy

**A lightweight, macOS- and Liquid Glass–inspired Wayland desktop environment for Arcade OS.**

Built with **Wayfire**, **Quickshell**, and a **Hyprland + greetd** greeter — engineered for smooth animations and low memory usage down to 2 GB RAM.

![Wayland](https://img.shields.io/badge/Wayland-Compositor-0B0D12?style=for-the-badge&logo=wayland&logoColor=00E5FF&labelColor=14171F&color=00E5FF)
![Wayfire](https://img.shields.io/badge/Desktop-Wayfire-0B0D12?style=for-the-badge&labelColor=14171F&color=C77DFF)
![Quickshell](https://img.shields.io/badge/Shell-Quickshell_QML-0B0D12?style=for-the-badge&labelColor=14171F&color=FF2D55)
![Hyprland](https://img.shields.io/badge/Greeter-Hyprland_%2B_greetd-0B0D12?style=for-the-badge&labelColor=14171F&color=39FF14)
![License](https://img.shields.io/badge/License-GPL--3.0--or--later-0B0D12?style=for-the-badge&labelColor=14171F&color=FF9AA2)

<br /><br />
<img src="docs/assets/arcade-candy-showcase.png" alt="Arcade Candy Dark & Light Theme Showcase" width="880" />

<br /><br />
<a href="docs/assets/arcade-candy-dark.jpg" target="_blank" rel="noopener noreferrer">
  <img src="https://img.shields.io/badge/Dark_Theme-Open_Full_Preview-C77DFF?style=for-the-badge&labelColor=0B0D12" alt="Open Dark Theme Preview" />
</a>
&nbsp;&nbsp;
<a href="docs/assets/arcade-candy-light.jpg" target="_blank" rel="noopener noreferrer">
  <img src="https://img.shields.io/badge/Light_Theme-Open_Full_Preview-00E5FF?style=for-the-badge&labelColor=14171F" alt="Open Light Theme Preview" />
</a>

</div>

---

> [!TIP]
> **Built for Speed & Low RAM:** Runs smoothly down to **1–2 GB RAM** with automatic Intel/AMD/NVIDIA/VM GPU detection, `earlyoom` + `zram` protection, and Liquid Glass Dark/Light theming.
> Starting a new session or AI handoff? Read [`PROGRESS.md`](PROGRESS.md) first.

## ✨ Overview

**Arcade Candy** delivers a cohesive Wayland experience across boot, login, desktop, and lockscreen:

| Layer | Technology | Package | Purpose |
|---|---|---|---|
| **Desktop Compositor** | Wayfire (`wayfire.ini`) | `arcade-compositor` | Stacking/floating windows, Magic Lamp (`squeezimize`) minimize, `zoom` transitions |
| **Desktop Shell** | Quickshell (`wlr-layer-shell`) | `arcade-compositor` | Top menu bar, liquid-edge drawers, edge borders, dock, launcher, wallpaper engine |
| **Session Lock** | Quickshell (`ext-session-lock-v1`) | `arcade-compositor` | PAM-authenticated lockscreen, MPRIS multi-wave media bar, power/session drawer |
| **Login Greeter** | Hyprland + `greetd` + Quickshell | `arcade-greeter` | Theme-aware login UI, dynamic session discovery, user switcher |

---

## ⚡ Key Capabilities

### Desktop Shell & Liquid-Edge UI
- **8 px Frame & 3 px Maximized Gap:** Lightweight thin edge strips and `18px` `Shape`-based concave corner fillets frame the screen while reserving a crisp `3px` wallpaper gap around maximized apps.
- **32 px Top Bar:** Features the Plymouth logo system menu, clean active application title (`Files`, `Console`, `Firefox`), a hover-expanding clock (`h:mm AP` → `ddd, MMM d · h:mm AP`), and right-side status icons (Notifications, Wi-Fi, Bluetooth, laptop Battery `%`).
- **Liquid-Edge Drawers:** Top-bar menus expand seamlessly from the bar edge with smooth `OutCubic` / `OutQuint` motion:
  - **System Menu:** `Wallpaper`, `Lock Screen`, `Change Session`, `Install Arcade OS` (live boot), `Restart`, and `Shut Down`.
  - **Performance & Media HUD:** Circular CPU and RAM arc gauges alongside live MPRIS media controls.
  - **Control Center:** Wi-Fi toggle + nearby network scanner, Bluetooth toggle, and vertical Sound & Brightness pill sliders.
- **Uniform Rounded Windows:** Enforces `14px` rounded corners on maximized/tiled GTK3/GTK4 windows (`gtk.css` + `overflow: hidden`) and Firefox (`widget.gtk.rounded-bottom-corners.enabled`).

### Dock, Launcher & Wallpaper Switcher
- **Floating Bottom Dock:** Pinned **Terminal** (`kgx`), **Browser** (`firefox`), and **Files** (`nautilus`) plus open Wayland windows via `ToplevelManager`, dock-targeted `squeezimize` minimize rectangles (`setRectangle`), launch bounce animation, and scroll-wheel icon resizing (`30px`–`56px`).
- **Bottom-Edge Search & `>` Command Launcher (`Super + Space`):** Grows dynamically out of the bottom border with animated height, keyboard navigation (`Up` / `Down` / `Return` / `Escape`), `.desktop` app filtering, and `>` system commands.
- **Native Wallpaper Engine (`>wallpaper`):** Dual-layer crossfading `WlrLayer.Background` renderer in Quickshell with bundled presets (`/usr/share/wallpapers/ArcadeCandy/`), user wallpapers (`~/Pictures/Wallpapers/`), persistence in `~/.config/arcade-candy/wallpaper`, and a **`+ Add Wallpaper`** file picker (`zenity` / `kdialog` / `tkinter`).

### Lockscreen & Login Greeter
- **Session Lock (`Super + L` / `Super + M`):** Uses `WlSessionLock` via Wayfire's `session-lock` plugin and PAM authentication, featuring a soft-faded album-art MPRIS card with 3-layer animated music waves and a right-edge bookmark menu (`Change Session`, `Restart`, `Power Off`).
- **2 GB RAM Optimized:** Eliminates full-screen ARGB overlays, removes offscreen MSAA FBO icon layers, disables `wobbly` mesh shaders, lazy-loads launcher indices, and gates lockscreen timers on `lock.locked`.

---

## 📁 Repository Structure

```text
Arcade-Candy/
├── LICENSE                                  # GPL-3.0-or-later license
├── PROGRESS.md                              # Session handoff, solved rules, and milestone tracker
├── README.md
├── docs/
│   ├── architecture.md                      # Compositor, shell, greeter, IPC, and Wayland protocols
│   ├── design-system.md                     # Palette tokens, geometry, typography, motion, RAM budget
│   ├── integration.md                       # Packaging & syncing with Arcade-OS/local-repo
│   └── keybinds.md                          # Shortcuts, mouse gestures, and '>' launcher commands
├── packages/
│   ├── arcade-compositor/                   # Wayfire session, desktop shell, lockscreen & themes
│   │   ├── PKGBUILD
│   │   ├── arcade-session
│   │   ├── arcade.desktop
│   │   ├── etc/
│   │   │   ├── arcade-candy/
│   │   │   │   ├── desktop/shell.qml        # Top bar, borders, drawers, dock, launcher & wallpaper engine
│   │   │   │   └── lock/shell.qml           # WlSessionLock + PAM lockscreen & multi-wave media bar
│   │   │   ├── firefox/arcade-candy.js      # Wayland rounded bottom corners preference
│   │   │   ├── pam.d/arcade-lock            # PAM auth rules for lockscreen
│   │   │   └── xdg/
│   │   │       ├── gtk-3.0/gtk.css          # Rounded maximized GTK3 window rules
│   │   │       ├── gtk-4.0/gtk.css          # Rounded maximized GTK4 + overflow clipping
│   │   │       └── wayfire/wayfire.ini      # Wayfire compositor config & autostart
│   │   └── usr/share/wallpapers/ArcadeCandy/
│   │       ├── angel-wings.jpg
│   │       ├── palm-reflection.jpg
│   │       └── the-end.jpg
│   └── arcade-greeter/                      # greetd + Hyprland + Quickshell login greeter
│       ├── PKGBUILD
│       ├── arcade-candy.conf
│       ├── arcade-greeter-session
│       └── etc/greetd/
│           ├── config.toml
│           ├── hypr-greeter.lua
│           └── shell.qml
└── scripts/
    ├── dev.sh                               # Main CLI: build | test | hotreload | iso | status
    ├── build-repo.sh                        # Standalone pacman repo builder
    └── test-nested.sh                       # Nested Wayfire test runner
```

---

## 🚀 Quick Start

```bash
# Build packages into ../Arcade-OS/local-repo and hot-reload the ISO (~60s)
./scripts/dev.sh hotreload

# Build Arch packages only (without rebuilding the ISO)
./scripts/dev.sh build

# Build packages and perform a clean full ISO build
./scripts/dev.sh iso

# Launch a nested session locally for quick UI testing
./scripts/dev.sh test

# Inspect git status and local-repo packages
./scripts/dev.sh status
```

---

## ⌨️ Essential Shortcuts

| Shortcut | Action |
|---|---|
| `Super + Space` | Open bottom-edge App & `>` Command Launcher (`>wallpaper` for wallpaper switcher) |
| `Super + Enter` | Open Terminal (`kgx`) |
| `Super + H` | Minimize window into dock (`squeezimize`) |
| `Super + F` | Toggle maximize |
| `Super + Q` | Close focused window |
| `Super + L` / `Super + M` | Lock session (`arcade-lock`) |

See [`docs/keybinds.md`](docs/keybinds.md) for the complete reference.

---

## 📚 Documentation

- [**Architecture**](docs/architecture.md) — Compositor, shell modules, IPC targets, and Wayland protocols
- [**Design System**](docs/design-system.md) — Color palette, spacing, typography, motion curves, and 2 GB RAM budget
- [**Arcade-OS Integration**](docs/integration.md) — `arcade-local` packaging, `hotreload`, and ISO profile setup
- [**Keybinds & Commands**](docs/keybinds.md) — Keyboard shortcuts, dock gestures, and `>` launcher commands

---

## 📄 License

Licensed under the **GNU General Public License v3.0 or later** — see [`LICENSE`](LICENSE) for details.
