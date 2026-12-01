# Arcade Crystal Architecture

Arcade Crystal owns 100% of the user-facing desktop experience while delegating low-level DRM/KMS/input/Wayland protocol handling to **Hyprland** and session management to **greetd**.

## Core Components

| Package | Role | Key Outputs |
|---|---|---|
| `arcade-compositor` | Wayland compositor + window rules + keybinds | `hyprland` config under `/etc/xdg/hypr/`, `/usr/share/wayland-sessions/arcade.desktop` |
| `arcade-shell` | Complete Crystal desktop UI (`wlr-layer-shell`) | Top menu bar, floating dock, Spotlight launcher, Control Center, OSD, notifications |
| `arcade-greeter` | Graphical login / live-session handoff | Greeter binary/UI + `/etc/greetd/config.toml` |

## Shell Modules (`packages/arcade-shell/src/`)

- **`bar/`** — Compact translucent top menu bar (Arcade menu, active window/workspace pill, system tray/status).
- **`dock/`** — Frosted floating bottom dock with pinned/running apps and hover magnification.
- **`launcher/`** — Spotlight-style centered glass search modal (`Super + Space`).
- **`control-center/`** — Quick-settings popover (Wi-Fi, Bluetooth, audio, brightness, Do Not Disturb, power).
- **`notifications/`** — Translucent toast stack + notification history.
- **`osd/`** — Minimal volume/brightness pill overlays.

## System Plumbing (Reused Upstream)

- **Portals:** `xdg-desktop-portal-hyprland`, `xdg-desktop-portal-gtk`
- **Audio:** `pipewire`, `wireplumber`
- **Network / Auth:** `networkmanager`, `polkit` authentication agent
- **Session lock:** Quickshell `WlSessionLock` (`SUPER + L`) with PAM authentication via `/etc/pam.d/arcade-lock`.
