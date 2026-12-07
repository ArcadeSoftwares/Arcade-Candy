# Arcade Candy — Project Progress & AI Session Handoff

> **Read this file first at the start of any new coding session.** It contains the complete context, architecture, rules, and current milestone status.

## 1. Project Identity & Repos

- **OS Repo:** `/home/abhi9av/Desktop/Arcade-OS` (archiso-based Arch Linux ISO, branch `main`, stock `linux` kernel + Plymouth).
- **GUI Repo:** `/home/abhi9av/Desktop/Arcade-Candy` (local folder `Arcade-Crystal`, branch `main`).
- **Desktop Name:** **Arcade Candy** — Lightweight sunset-mahogany Liquid Glass Wayland DE built on **Wayfire** (desktop session) + **Hyprland** (greeter) + **Quickshell** (`wlr-layer-shell`, `ext-session-lock-v1`, `wlr-foreign-toplevel-management-v1`) + **greetd**.
- **License:** GPL-3.0-or-later ([LICENSE](LICENSE)).

## 2. Package Architecture

- **`packages/arcade-compositor/`** (`0.1.0-44`) -> Depends on `wayfire`, `quickshell`, `adwaita-cursors`, `inter-font`, `zenity`, `xdg-desktop-portal-wlr`, `gnome-console`, `nautilus`, `firefox`, `swaybg`, `qt6-wayland`, `polkit`, `gtk4`, `libadwaita`, `json-glib`, `wlr-randr`. Installs:
  - `/usr/bin/arcade-session` & `/usr/share/wayland-sessions/arcade.desktop` (`Arcade Candy`)
  - `/usr/bin/arcade-settings` (GTK4/Libadwaita System Settings with Users & Accounts + Profile Pictures)
  - `/etc/xdg/wayfire/wayfire.ini` (Wayfire compositor config)
  - `/etc/xdg/gtk-3.0/gtk.css` & `/etc/xdg/gtk-4.0/gtk.css` (copied to `~/.config/` on session start for `14px` rounded maximized windows)
  - `/usr/lib/firefox/defaults/pref/arcade-candy.js` (`widget.gtk.rounded-bottom-corners.enabled = true`)
  - `/etc/arcade-candy/desktop/shell.qml` (Top Bar, Edge Borders & CornerFillets, Liquid-Edge Drawers, Bottom Dock, Caelestia-style Launcher, `~/Desktop` Icons)
  - `/etc/arcade-candy/lock/shell.qml` (`WlSessionLock` + PAM lockscreen + One UI multi-wave MPRIS player + `Change Session`/Power bookmark)
  - `/etc/pam.d/arcade-lock`
- **`packages/arcade-greeter/`** (`0.1.0-20`, tagged `login-screen-rc1`) -> Builds `arcade-greeter` (`greetd`, `quickshell`, `hyprland`, `upower`, `adwaita-cursors`, `noto-fonts`). Installs `/usr/bin/arcade-greeter-session`, `/etc/arcade-candy/greetd/{config.toml,hypr-greeter.lua,shell.qml}`, and systemd drop-in `/usr/lib/systemd/system/greetd.service.d/arcade-candy.conf`.

## 3. Critical Rules & Gotchas (Already Solved)

1. **Wayfire `ext-session-lock-v1` & `qs ipc -p`:**
   - `wayfire.ini` MUST include `session-lock` in `[core] plugins` for `WlSessionLock` to work, and `foreign-toplevel` so `ToplevelManager` works.
   - Because `lock/shell.qml` is launched via `-p /etc/arcade-candy/lock/shell.qml` (not `~/.config/quickshell`), all IPC calls MUST pass `-p /etc/arcade-candy/lock/shell.qml`, with `ARCADE_LOCK_NOW=1 quickshell -p ...` as a fallback.
2. **Maximized Window Gap (`ExclusionMode.Auto`):**
   - `Quickshell` `PanelWindow` with `ExclusionMode.Auto` computes exclusive zones from `implicitWidth` / `implicitHeight` (ignoring manual `exclusiveZone` overrides). Use `implicitWidth: 11` / `implicitHeight: 11` (`8px` bar + `3px` transparent gap) and declare `topBarWindow` / `bottomBorderWindow` before Left/Right strips (plus `margins.left: -11; margins.right: -11` on `topBarWindow`) so bars span `0..width` with zero corner gaps.
3. **2 GB RAM Performance Rules:**
   - Never use a full-screen `1920×1080` transparent `Overlay` `PanelWindow` for borders; use thin `11px` edge strips + four `18×18` `Shape`-based `CornerFillet` windows.
   - Avoid `layer.enabled: true` / `layer.samples: 4` on `VectorIcon` and avoid `Canvas` for static fillets.
   - Gate `lock/shell.qml` background `Timer`s (`statusProc`, `mediaPos`, `waveCanvas`) on `lock.locked` so the lock daemon uses 0% polling CPU while unlocked.
   - Keep `wobbly` disabled in `wayfire.ini` for smooth software-rendered VM dragging.
4. **Zero-Black-Screen Unlock Transitions:**
   - Never fade `bgLayer` or root `scene` to `opacity: 0` while `lock.locked === true` or before `Greetd.launch()`.
5. **Live Boot Installer UX & Calamares Parity:**
   - On live boot (`/run/archiso`), `wayfire.ini` skips `kgx` auto-launch and starts **Calamares** automatically.
   - `calamares-core` / `Arcade-OS` uses `shellprocess@greetd` (no `$var` shell variables!) to strip `[initial_session]` from `/etc/arcade-candy/greetd/config.toml` and remove `/etc/sudoers.d/calamares`, `removeuser.conf` removes `arcade`, `etc/passwd` keeps a trailing `\n`, `group`/`gshadow` stay synced, `etc/sudoers` includes `%wheel` + `@includedir /etc/sudoers.d`, and `build.sh` runs `sync_core` before `hotreload_workspace`.
6. **GPU Auto-Detection & Low-RAM Safeguards:**
   - `arcade-session` and `arcade-greeter-session` auto-detect VirtualBox/`vmwgfx` (`LIBGL_ALWAYS_SOFTWARE=1`, `WLR_DRM_NO_ATOMIC=1`, `AQ_NO_ATOMIC=1`, `WLR_DRM_NO_MODIFIERS=1`, `QSG_RENDER_LOOP=basic`, `QT_QUICK_BACKEND=software`, `LP_NUM_THREADS=2`, `/tmp/arcade-wayfire-vm.ini` with `fade`), proprietary NVIDIA (`GBM_BACKEND=nvidia-drm`, `__GLX_VENDOR_LIBRARY_NAME=nvidia`, `WLR_NO_HARDWARE_CURSORS=1`, `nvidia_drm.modeset=1`), and Intel/AMD real hardware (hardware GL + hardware cursors).
   - `Image` elements use `sourceSize` bounds (`quickshell` ~145 MiB in VM); `Arcade-OS` includes `zram-generator`, `earlyoom` (protecting `wayfire`/`quickshell`/`greetd`), `base-devel`, `git`, `wl-clipboard`, and `en_US.UTF-8` locale.
7. **Unified Battery, Click-Only Top Bar, App Discovery & User Avatars:**
   - `UPower.displayDevice.percentage` (`0.0..1.0`) is multiplied by `100` and rendered with the same horizontal fill-bar style across `TopBar`, `ControlCenter`, `lock/shell.qml`, and `greetd/shell.qml`.
   - `TopBar.qml` center clock and right status/battery open on click (no hover flicker); `installedAppsProc` refreshes on menu/spotlight open without a 60-app cap; `arcade-settings` Users & Accounts saves `~/.face` + `/var/lib/AccountsService/icons/<user>` shown across Settings, Applications Menu, Lockscreen, and Greeter (`scale = 1` in `hypr-greeter.lua`).

## 4. Milestone Tracker

- [x] **Milestone 0 — Base OS & Scaffold:** Stripped KDE/SDDM from `Arcade-OS`, kept stock `linux` kernel + Plymouth, created `Arcade-Candy` repo structure and docs.
- [x] **Milestone 1 — Login GUI (`arcade-greeter`, tagged `login-screen-rc1`):** `greetd` + Hyprland + Quickshell greeter with dynamic session picker, user switcher, and liquid-edge UI.
- [x] **Milestone 2 — Main Desktop (`arcade-compositor` + `desktop/shell.qml`):**
  - [x] 32 px macOS/KDE-style Top Bar (Plymouth logo menu, clean active app name, hover-expanding Clock, Wi-Fi/BT/Battery status) + liquid-edge System Menu, CPU/RAM/Media HUD, and Control Center with vertical Sound & Brightness pill sliders.
  - [x] Thin `8px` edge strips + `3px` maximized window gap + `18px` `Shape` `CornerFillet`s + GTK3/GTK4/Firefox rounded maximized corners.
  - [x] Bottom Dock (`Terminal`, `Browser`, `Files` + running windows, `setRectangle` dock-targeted `squeezimize`, launch bounce) + Caelestia-style bottom-edge Search & `>` Command Launcher (`Super + Space`).
  - [x] 2 GB RAM optimization (zero full-screen ARGB overlay, zero MSAA FBOs, gated lockscreen timers, lazy launcher indexing, `wobbly` disabled).
- [x] **Milestone 3 — Lockscreen (`lock/shell.qml`):** `WlSessionLock` (`Super + L` / `Super + M`) with PAM unlock, soft-faded MPRIS media bar with 3-layer animated music waves, and right-edge `Change Session` / `Restart` / `Power Off` bookmark tab.
- [x] **Milestone 4 — Installed System Parity:** Calamares (`shellprocess@greetd`, `removeuser`, `sudoers`, `passwd`/`group`/`gshadow`, `grubcfg`), `earlyoom` + `zram-generator`, GPU auto-detection, Users & Accounts settings, and `README.md` showcase verified and committed.

## 5. Automation Commands

```bash
./scripts/dev.sh hotreload   # Build Candy packages + hot-reload Arcade-OS ISO (~60s)
./scripts/dev.sh build       # Build packages into ../Arcade-OS/local-repo
./scripts/dev.sh iso         # Build packages + clean Arcade-OS ISO
./scripts/dev.sh test        # Launch nested Wayfire/Hyprland session
./scripts/dev.sh status      # Show git status & local-repo packages
```
