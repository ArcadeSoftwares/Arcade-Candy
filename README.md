<div align="center">

<img src="docs/assets/arcade-candy-logo.png" alt="Arcade Candy Logo" width="130" />

# Arcade Candy

**A lightweight, Liquid Glass–inspired Wayland desktop environment for Arcade OS.**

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
> Built with **Wayfire**, **Quickshell**, and **Hyprland + greetd** — optimized for smooth performance down to **1–2 GB RAM** with automatic Intel/AMD/NVIDIA/VM GPU detection.

## ✨ Stack

| Component | Technology | Package | Role |
|---|---|---|---|
| **Compositor** | Wayfire | `arcade-compositor` | Stacking/floating WM, smooth animations, `session-lock` |
| **Desktop Shell** | Quickshell (QML) | `arcade-compositor` | Top bar, Control Center, HUD, dock, launcher, wallpapers |
| **Settings App** | GTK4 + Libadwaita | `arcade-compositor` | Displays, input, themes, users & profile pictures |
| **Lockscreen** | `WlSessionLock` + PAM | `arcade-compositor` | Media controls, battery/network status, power drawer |
| **Login Greeter** | Hyprland + `greetd` | `arcade-greeter` | Theme-aware login UI, session picker, user avatars |

---

## 🚀 Quick Start

```bash
# Build packages into ../Arcade-OS/local-repo and hot-reload the ISO
./scripts/dev.sh hotreload

# Build Arch packages only
./scripts/dev.sh build

# Run a nested Wayfire test session
./scripts/dev.sh test
```

---

## ⌨️ Essential Shortcuts

| Shortcut | Action |
|---|---|
| `Super + Space` | App & `>` Command Launcher |
| `Ctrl + Space` | Spotlight & Wallpaper Switcher |
| `Super + Enter` | Open Terminal (`kgx`) |
| `Super + H` / `Super + F` | Minimize / Toggle Maximize |
| `Super + Q` | Close Focused Window |
| `Super + L` | Lock Session |

---

## 📚 Docs & License

- [Architecture](docs/architecture.md) · [Design System](docs/design-system.md) · [Integration](docs/integration.md) · [Keybinds](docs/keybinds.md) · [Progress](PROGRESS.md)
- Licensed under **GPL-3.0-or-later** — see [`LICENSE`](LICENSE).
