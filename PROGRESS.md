# Arcade Crystal — Project Progress & AI Session Handoff

> **Read this file first at the start of any new coding session.** It contains the complete context, architecture, rules, and current milestone status so no re-explanation is needed.

## 1. Project Identity & Repos

- **OS Repo:** `/home/abhi9av/Desktop/Arcade-OS` (archiso-based Arch Linux ISO, branch `main`, stock `linux` kernel, KDE/Plasma stripped; `pre-kde-removal` git tag preserves old KDE state).
- **GUI Repo:** `/home/abhi9av/Desktop/Arcade-Crystal` (this repo, branch `main`).
- **Desktop Name:** **Arcade Crystal** — Apple-inspired, minimal **Liquid Glass** Wayland DE built on **Hyprland (`0.57+` Lua)** + **Quickshell** (`wlr-layer-shell`) + **greetd**.
- **License:** GPL-3.0-or-later (`LICENSE`).

## 2. Architecture Overview

- `packages/arcade-compositor/` (`0.1.0-4`) -> Builds `arcade-compositor` (`hyprland`, `xdg-desktop-portal-hyprland`, `gnome-console`, `swaybg`, `qt6-wayland`, `polkit`). Installs `/usr/bin/arcade-session`, `/usr/share/wayland-sessions/arcade.desktop`, and `/etc/xdg/hypr/hyprland.lua`.
- `packages/arcade-shell/` -> (Upcoming) Builds `arcade-shell`: custom `bar/`, `dock/`, `launcher/`, `control-center/`, `notifications/`, `osd/`.
- `packages/arcade-greeter/` (`0.1.0-14`) -> Builds `arcade-greeter` (`greetd`, `quickshell`, `hyprland`, `noto-fonts`). Installs `/usr/bin/arcade-greeter-session`, `/etc/arcade-crystal/greetd/{config.toml,hypr-greeter.lua,shell.qml}` and systemd drop-in `/usr/lib/systemd/system/greetd.service.d/arcade-crystal.conf`.

## 3. Critical Rules & Gotchas (Already Solved)

1. **Hyprland `0.57+` uses Lua + `start-hyprland`:** Configs MUST use Lua syntax (`hyprland.lua` with `hl.monitor`, `hl.config`, `hl.bind`, `hl.on("hyprland.start", ...)`), launched via `/usr/bin/start-hyprland -- --config ...`. Both `arcade-session` and `arcade-greeter-session` redirect stdout/stderr to `/tmp/*.log` so the Hyprland ASCII banner never prints on `tty1` (including on `SUPER + M`, `Restart`, or `Shut Down`).
2. **Greeter compositor must support `wlr-layer-shell`:** `cage` does NOT support `wlr-layer-shell`, so Quickshell `PanelWindow` greeters must run inside `Hyprland` (`hypr-greeter.lua`), and `shell.qml` lets `Greetd.launch(["arcade-session"])` exit Quickshell cleanly so `hyprctl dispatch 'hl.dsp.exit()'` runs and hands VT1 to the user session.
3. **No `/etc/greetd/` or `plymouth-quit` conflicts:** Put Crystal greeter configs in `/etc/arcade-crystal/greetd/` with `ExecStart=/usr/bin/greetd --config /etc/arcade-crystal/greetd/config.toml` in `greetd.service.d/arcade-crystal.conf`. Do NOT add `Conflicts=plymouth-quit.service` (causes boot hang at 100%); use `systemd.show_status=false rd.systemd.show_status=false` in bootloader entries instead.
4. **Pacman repo priority:** `Arcade-OS/build.sh` puts `LOCAL_REPO_DIR` (`Arcade-OS/local-repo`) **before** `CORE_REPO_DIR` (`ArcadeLinux-Core/calamares-core`) in `[arcade-local]`.
5. **Live ISO autologin, guest vs registered login, & Calamares:** `greetd` `[initial_session]` boots `arcade-session` as `arcade` (empty password, `nullok` in PAM), and `hyprland.lua` auto-launches `calamares` when `/run/archiso` exists. Logging out (`SUPER + M`) shows the macOS-style Quickshell greeter, where `arcade` allows empty-password Enter, registered users require a password, and `Greetd.cancelSession()` resets failed attempts.

## 4. Milestone Tracker

- [x] **Milestone 0 — Base OS & Scaffold:** Stripped KDE/SDDM from `Arcade-OS`, kept stock `linux` kernel + Plymouth (`Made with ❤ by Abhinav` + cyan breathing glow + 100% bottom loader), created `Arcade-Crystal` repo structure, `LICENSE`, and design system docs.
- [x] **Milestone 1 — Login GUI & Hyprland Session:**
  - [x] `arcade-compositor` (`0.1.0-4`): Hyprland `0.57+` Lua config, `gnome-console` (`kgx`) with `:minimize,maximize,close` buttons, `swaybg`, live ISO Calamares autostart.
  - [x] `arcade-greeter` (`0.1.0-14`): macOS-style Quickshell Liquid Glass lockscreen (`shell.qml`), `arcade-greeter-session` (silent `tty1`), `[initial_session]` live autologin, guest vs registered password handling, `Restart`/`Shut Down` controls.
  - [x] `build.sh --hotreload` & `scripts/dev.sh hotreload` (~60s local-repo + squashfs repack).
- [ ] **Milestone 2 — `arcade-shell` Core (Quickshell):**
  - [ ] Top menu bar (`bar/`): Arcade menu, active window/workspace pill, clock, status icons.
  - [ ] Floating bottom dock (`dock/`): Pinned + running apps, Calamares installer icon on live ISO.
  - [ ] Spotlight launcher (`launcher/`): `SUPER + Space` centered frosted glass app/command search.
- [ ] **Milestone 3 — System Controls & Polish:**
  - [ ] Control Center (`control-center/`): Wi-Fi, Bluetooth, volume, brightness, power menu.
  - [ ] OSD & Notifications (`osd/`, `notifications/`).
  - [x] Post-login `WlSessionLock` screen (`SUPER + L`) with PAM password authentication and an animated wallpaper-backed unlock.
- [ ] **Milestone 4 — Installed System Parity:**
  - [ ] Verify Calamares installs `arcade-compositor`, `arcade-shell`, `arcade-greeter`, and configures `greetd` (without `[initial_session]` if password login is desired) cleanly on the target disk.

## 5. Automation Commands

```bash
# Build all packages -> Arcade-OS/local-repo/ and refresh DB
./scripts/dev.sh build

# Fast ~60s ISO repack (updates local-repo + airootfs in existing work/)
./scripts/dev.sh hotreload

# Test Hyprland config in a nested window on host (1s loop)
./scripts/dev.sh test

# Full clean ISO build (use when changing upstream packages.x86_64)
./scripts/dev.sh iso

# Check package & repo status
./scripts/dev.sh status
```
