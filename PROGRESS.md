# Arcade Crystal — Project Progress & AI Session Handoff

> **Read this file first at the start of any new coding session.** It contains the complete context, architecture, rules, and current milestone status so no re-explanation is needed.

## 1. Project Identity & Repos

- **OS Repo:** `/home/abhi9av/Desktop/Arcade-OS` (archiso-based Arch Linux ISO, branch `main`, stock `linux` kernel, KDE/Plasma stripped; `pre-kde-removal` git tag preserves old KDE state).
- **GUI Repo:** `/home/abhi9av/Desktop/Arcade-Crystal` (this repo, branch `main`).
- **Desktop Name:** **Arcade Crystal** — Apple-inspired, minimal **Liquid Glass** Wayland DE built on **Hyprland** + custom shell (`wlr-layer-shell`) + **greetd**.
- **License:** GPL-3.0-or-later (`LICENSE`).

## 2. Architecture Overview

- `packages/arcade-compositor/` -> Builds `arcade-compositor` (`hyprland`, `xdg-desktop-portal-hyprland`, `foot`, `swaybg`, `qt6-wayland`, `polkit`). Installs `/usr/bin/arcade-session`, `/usr/share/wayland-sessions/arcade.desktop`, and `/etc/xdg/hypr/hyprland.conf`.
- `packages/arcade-shell/` -> (Upcoming) Builds `arcade-shell`: custom `bar/`, `dock/`, `launcher/`, `control-center/`, `notifications/`, `osd/`.
- `packages/arcade-greeter/` -> Builds `arcade-greeter` (`greetd`, `greetd-regreet`, `cage`, `noto-fonts`). Installs `/etc/arcade-crystal/greetd/{config.toml,regreet.toml,regreet.css}` and systemd drop-in `/usr/lib/systemd/system/greetd.service.d/arcade-crystal.conf`.

## 3. Critical Rules & Gotchas (Already Solved)

1. **No `/etc/greetd/` file conflicts:** `greetd` owns `/etc/greetd/config.toml` and `greetd-regreet` owns `/etc/greetd/regreet.toml`. Always put Arcade Crystal's greeter configs in `/etc/arcade-crystal/greetd/` and override `ExecStart` via `greetd.service.d/arcade-crystal.conf`.
2. **Pacman repo priority:** `Arcade-OS/build.sh` puts `LOCAL_REPO_DIR` (`Arcade-OS/local-repo`) **before** `CORE_REPO_DIR` (`ArcadeLinux-Core/calamares-core`) in `[arcade-local]`. Always publish Crystal `.pkg.tar.zst` files to `Arcade-OS/local-repo/` and refresh `arcade-local.db.tar.gz`.
3. **Live ISO user:** User `arcade` has an empty password (`pam_unix.so ... nullok`). `calamares` runs via `sudo --preserve-env=WAYLAND_DISPLAY,XDG_RUNTIME_DIR,QT_QPA_PLATFORM /usr/bin/calamares` (`SUPER + I` in Hyprland).
4. **TTY fallback:** On raw `TERM=linux` consoles, `starship` is disabled and `fetch.sh` uses `config-tty.jsonc`.

## 4. Milestone Tracker

- [x] **Milestone 0 — Base OS & Scaffold:** Stripped KDE/SDDM from `Arcade-OS`, kept stock `linux` kernel + Plymouth (`Created/Made with heart by Abhinav`), created `Arcade-Crystal` repo structure & design system docs.
- [x] **Milestone 1 — Login GUI & Basic Hyprland Session:** Built `arcade-compositor` (`0.1.0-1`) and `arcade-greeter` (`0.1.0-2`), enabled `greetd.service` in `Arcade-OS`, updated `Arcade-OS/build.sh` info.
- [ ] **Milestone 2 — `arcade-shell` Core (Quickshell / GTK4):**
  - [ ] Top menu bar (`bar/`): Arcade menu, active window/workspace pill, clock, status icons.
  - [ ] Floating bottom dock (`dock/`): Pinned + running apps, Calamares installer icon on live ISO.
  - [ ] Spotlight launcher (`launcher/`): `SUPER + Space` centered frosted glass app/command search.
- [ ] **Milestone 3 — System Controls & Polish:**
  - [ ] Control Center (`control-center/`): Wi-Fi, Bluetooth, volume, brightness, power menu.
  - [ ] OSD & Notifications (`osd/`, `notifications/`).
  - [ ] Custom `arcade-greeter` UI (optional replacement for `regreet`).
- [ ] **Milestone 4 — Installed System Parity:**
  - [ ] Verify Calamares installs `arcade-compositor`, `arcade-shell`, `arcade-greeter`, and enables `greetd.service` cleanly on the target disk.

## 5. Automation Commands

```bash
# Build all packages -> Arcade-OS/local-repo/ and refresh DB
./scripts/dev.sh build

# Test Hyprland config in a nested window on host (fast loop)
./scripts/dev.sh test

# Build packages + compile full Arcade-OS ISO
./scripts/dev.sh iso

# Check package & repo status
./scripts/dev.sh status
```
