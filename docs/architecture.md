# Arcade Candy Architecture

**Arcade Candy** owns 100% of the user-facing desktop experience while delegating DRM/KMS/input/Wayland protocol handling to **Wayfire** (desktop session), **Hyprland** (greeter), and session management to **greetd**.

## Core Packages

| Package | Role | Key Outputs |
|---|---|---|
| `arcade-compositor` | Wayland compositor + desktop UI + lockscreen | `/etc/xdg/wayfire/wayfire.ini`, `/etc/arcade-candy/desktop/shell.qml`, `/etc/arcade-candy/lock/shell.qml`, `/etc/xdg/gtk-{3.0,4.0}/gtk.css`, `/usr/share/wayland-sessions/arcade.desktop` |
| `arcade-greeter` | Graphical login / live-session handoff | `/etc/arcade-candy/greetd/{config.toml,hypr-greeter.lua,shell.qml}`, `/usr/bin/arcade-greeter-session` |
| `arcade-shell` | Legacy standalone module scaffold | Superseded by active shell in `packages/arcade-compositor/etc/arcade-candy/desktop/shell.qml` |

## Desktop Shell (`desktop/shell.qml`)

- **Edge Borders & Corner Fillets:** Thin `8px` Left/Right/Bottom strips (`11px` exclusive zone for a `3px` maximized gap) + four `18×18` `Shape`-based concave `CornerFillet` windows.
- **32 px Top Bar (`topBarWindow`):**
  - **Left:** Plymouth white logo system menu trigger + clean bold active application name (`Files`, `Console`, `Firefox`, etc.).
  - **Center:** Clock (`h:mm AP`, expands on hover to `ddd, MMM d · h:mm AP`, click toggles the liquid-edge CPU/RAM/Media HUD).
  - **Right:** Status cluster (Notifications, Wi-Fi, Bluetooth, laptop Battery `%`), click toggles the liquid-edge Control Center (Wi-Fi networks, Bluetooth, vertical Sound & Brightness pill sliders).
- **Bottom Dock (`bottomDockWindow`):** Pinned `Terminal` (`kgx`), `Browser` (`firefox`), `Files` (`nautilus`) + running Wayland windows (`ToplevelManager` + `setRectangle` for Wayfire `squeezimize` magic-lamp minimize), launch bounce animation, and `2×2` SVG Menu trigger.
- **Bottom-Edge Launcher (`arcade-launcher` IPC / `Super + Space`):** Liquid-edge search modal with animated dynamic height, app search, keyboard navigation, and `>` command mode (`Lock Screen`, `Change Session`, `Install Arcade OS`, `Restart`, `Shut Down`, `Light Mode`, `Dark Mode`).

## Lockscreen (`lock/shell.qml`)

- Activated via `qs ipc -p /etc/arcade-candy/lock/shell.qml call arcade-lock activate` (`Super + L` / `Super + M` / top-bar System Menu), with `ARCADE_LOCK_NOW=1` direct-launch fallback.
- Uses `WlSessionLock` (`ext-session-lock-v1`, enabled via Wayfire `session-lock` plugin), PAM (`/etc/pam.d/arcade-lock`), soft-faded MPRIS media card with 3-layer animated music waves, and right-edge `Change Session` / `Restart` / `Power Off` bookmark tab.
