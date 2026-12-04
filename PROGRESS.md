# Arcade Candy — Project Progress & AI Session Handoff

> **Read this file first at the start of any new coding session.** It contains the complete context, architecture, rules, known bugs, and current milestone status so no re-explanation is needed.

## 1. Project Identity & Repos

- **OS Repo:** `/home/abhi9av/Desktop/Arcade-OS` (archiso-based Arch Linux ISO, branch `main`, stock `linux` kernel, KDE/Plasma stripped; `pre-kde-removal` git tag preserves old KDE state).
- **GUI Repo:** `/home/abhi9av/Desktop/Arcade-Candy` (this repo, branch `main`).
- **Desktop Name:** **Arcade Candy** — Theme-aware macOS-inspired Wayland DE built on **Wayfire** (desktop session) + **Hyprland** (greeter) + **Quickshell** (`wlr-layer-shell`, `ext-session-lock-v1`, `wlr-foreign-toplevel-management-v1`) + **greetd**.
- **Git Tag:** `login-screen-rc1` marks the near-final login/greeter UI (`greetd/shell.qml`).
- **License:** GPL-3.0-or-later (`LICENSE`).

## 2. Architecture Overview

- `packages/arcade-compositor/` -> Builds `arcade-compositor` (`wayfire`, `quickshell`, `adwaita-cursors`, `inter-font`, `xdg-desktop-portal-wlr`, `gnome-console`, `nautilus`, `firefox`, `swaybg`, `qt6-wayland`, `polkit`). Installs:
  - `/usr/bin/arcade-session` (`XDG_CURRENT_DESKTOP="Arcade Candy"`, launches `wayfire -c /etc/xdg/wayfire/wayfire.ini`)
  - `/usr/share/wayland-sessions/arcade.desktop` (`DesktopNames=Arcade Candy`)
  - `/etc/xdg/wayfire/wayfire.ini`, `/etc/xdg/gtk-{3.0,4.0}/gtk.css`, `/usr/lib/firefox/defaults/pref/arcade-candy.js`
  - `/etc/arcade-candy/desktop/shell.qml` (32 px Top Bar, Liquid-Edge Drawers, Bottom Dock, Caelestia-style Bottom-Edge Launcher, `~/Desktop` Icons)
  - `/etc/arcade-candy/lock/shell.qml` (`WlSessionLock` + PAM lockscreen + One UI multi-wave media bar + `Change Session` / Power bookmark)
  - `/etc/pam.d/arcade-lock`
- `packages/arcade-shell/` -> (Legacy scaffold; active desktop UI currently lives in `arcade-compositor/etc/arcade-candy/desktop/shell.qml`).
- `packages/arcade-greeter/` (`0.1.0-19`) -> Builds `arcade-greeter` (`greetd`, `quickshell`, `hyprland`, `upower`, `adwaita-cursors`, `noto-fonts`). Installs `/usr/bin/arcade-greeter-session`, `/etc/arcade-candy/greetd/{config.toml,hypr-greeter.lua,shell.qml}`, and systemd drop-in `/usr/lib/systemd/system/greetd.service.d/arcade-candy.conf`.

## 3. Critical Rules & Gotchas (Already Solved)

1. **Greeter vs Desktop Compositors:**
   - Greeter (`arcade-greeter`) runs on **Hyprland `0.57+` Lua** (`hypr-greeter.lua` via `start-hyprland`) and works cleanly with `wlr-layer-shell` + `Greetd`. Tagged `login-screen-rc1`.
   - Desktop (`arcade-compositor`) switched from Hyprland -> LabWC -> **Wayfire** (`wayfire.ini`) so normal stacking/floating windows, titlebar minimize/maximize/close (`-`, `□`, `×`), drag-to-resize borders, and shader-based minimize animations (`squeezimize`) work natively.
   - `wayfire.ini` MUST include `foreign-toplevel` in `[core] plugins` so Quickshell's `ToplevelManager.toplevels` can see, minimize, and restore windows without spawning duplicate instances.
2. **Zero-Black-Screen Unlock Transitions:**
   - Never fade `bgLayer` or the root `WlSessionLockSurface` `scene` to `opacity: 0` while `lock.locked === true` or before `Greetd.launch()`, as Wayland hides the desktop underneath until unlock completes. Fade only the UI chrome + dark scrim while scaling `bgLayer` slightly (`1.0 -> 1.04`).
3. **No `/etc/greetd/` or `plymouth-quit` conflicts:** Put Candy greeter configs in `/etc/arcade-candy/greetd/` with `ExecStart=/usr/bin/greetd --config /etc/arcade-candy/greetd/config.toml`.
4. **Pacman repo priority:** `Arcade-OS/build.sh` puts `LOCAL_REPO_DIR` (`Arcade-OS/local-repo`) **before** `CORE_REPO_DIR` (`ArcadeLinux-Core/calamares-core`) in `[arcade-local]`.
5. **QML Validation:** Always run `/usr/lib/qt6/bin/qmllint` on modified `.qml` files before committing.

## 4. Known Bugs / Next Fixes (Main Desktop)

- [ ] **Main Desktop Stabilization (`wayfire.ini` + `desktop/shell.qml`):**
  - User reported the main desktop currently has multiple bugs in live testing (window/dock/animation stability).
  - Verify `wayfire` + `foreign-toplevel` + `squeezimize` (Magic Lamp) behavior in live VM (`SUPER + M` / `SUPER + L` lockscreen, dock minimize/restore without duplicate instances, Firefox icon/launch, Top Bar hover pills, and Desktop Icons).
  - Audit `wayfire.ini` for any missing Wayfire plugins, keybinds, or focus/window-rule quirks and stabilize the full desktop experience.

## 5. Milestone Tracker

- [x] **Milestone 0 — Base OS & Scaffold:** Stripped KDE/SDDM from `Arcade-OS`, kept stock `linux` kernel + Plymouth, created `Arcade-Candy` repo structure and docs.
- [x] **Milestone 1 — Login GUI (`arcade-greeter`, tagged `login-screen-rc1`):**
  - [x] Theme-aware solid surfaces (`gsettings` light/dark), `8px` outer border with `CornerFillet` inner curves, expanding top-right status dock, bottom liquid-expanding action dock with red `Cancel`/`Back`, dynamic valid `.desktop` session filtering with sliding selection pill, user picker (`+` New Session), and smooth unlock transition.
- [x] **Milestone 2 — Main Desktop (`arcade-compositor` + `desktop/shell.qml`):**
  - [x] 32 px macOS/KDE-style Top Bar (Plymouth logo menu, clean active app name, hover-expanding Clock, Wi-Fi/BT/Battery status) + liquid-edge System Menu, CPU/RAM/Media HUD, and Control Center with vertical Sound & Brightness pill sliders.
  - [x] Thin `8px` edge strips + `3px` maximized window gap + `18px` `Shape` `CornerFillet`s + GTK3/GTK4/Firefox rounded maximized corners.
  - [x] Bottom Dock (`Terminal`, `Browser`, `Files` + running windows, `setRectangle` dock-targeted `squeezimize`, launch bounce) + Caelestia-style bottom-edge Search & `>` Command Launcher (`Super + Space`).
  - [x] 2 GB RAM optimization (zero full-screen ARGB overlay, zero MSAA FBOs, gated lockscreen timers, lazy launcher indexing, `wobbly` disabled).
- [x] **Milestone 3 — Lockscreen (`lock/shell.qml`):**
  - [x] Post-login `WlSessionLock` screen (`SUPER + L` / `SUPER + M`) with PAM password auth, live MPRIS media controls, and zero-black-flash macOS lock/unlock transitions.
- [ ] **Milestone 4 — Installed System Parity:**
  - [ ] Verify Calamares installs `arcade-compositor`, `arcade-greeter`, and `wayfire` cleanly on target disk.

## 6. Automation Commands

```bash
# Build all packages -> Arcade-OS/local-repo/ and refresh DB
./scripts/dev.sh build

# Fast ~60s ISO repack (updates local-repo + airootfs in existing work/)
./scripts/dev.sh hotreload

# Full clean ISO build (use when changing upstream packages.x86_64)
./scripts/dev.sh iso

# Check package & repo status
./scripts/dev.sh status
```
