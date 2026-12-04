# Arcade Candy

**Arcade Candy** is the custom Wayland desktop environment for **Arcade OS** — combining a **Wayfire** stacking Wayland desktop with **Quickshell** (`wlr-layer-shell` + `ext-session-lock-v1`) and a theme-aware macOS-inspired interface.

> **New coding session / AI assistant?** Start by reading [PROGRESS.md](PROGRESS.md) — it holds the full project context, solved gotchas, and milestone checklist.

## Key Components

- **Desktop Session (`arcade-compositor`)**:
  - **Wayfire** stacking Wayland compositor (`Arcade Candy`) with native floating windows, drag-to-resize borders, dock-targeted Magic Lamp (`squeezimize`) minimize/restore animations, `zoom` open/close animations (`400ms`), and a `3px` wallpaper gap around maximized apps.
  - **32 px Top Bar & Liquid-Edge Drawers** with Plymouth white logo System Menu, clean active application name, hover-expanding center clock + circular CPU/RAM/Media HUD, and Wi-Fi/Bluetooth/vertical Sound & Brightness Control Center.
  - **Bottom Dock & Caelestia-Style Launcher** powered by `ToplevelManager` (pinned Terminal, Browser, Files + `setRectangle` minimize targeting, launch bounce animation, and bottom-edge `Super + Space` search & `>` command launcher).
  - **Screen Lock** (`WlSessionLock` via Wayfire `session-lock` + PAM) with smooth macOS-style lock/unlock transitions, soft-faded MPRIS media card with 3-layer animated music waves, right-edge `Change Session` / `Restart` / `Power Off` bookmark tab, and `8px` liquid-edge frame.
- **Login Greeter (`arcade-greeter`)**:
  - **greetd + Quickshell** login screen with liquid-edge outer border, expanding status dock (Wi-Fi, Bluetooth, Volume, Battery, Date/Time), bottom liquid-expanding action dock, dynamic session discovery, and user picker.

## Repository Structure

```text
Arcade-Candy/
├── LICENSE                  # GPL-3.0-or-later
├── PROGRESS.md              # Session handoff, solved rules, and milestone tracker
├── docs/
│   ├── architecture.md      # Compositor, shell, greeter, and system portal stack
│   ├── design-system.md     # Theme-aware design tokens: colors, radii, typography, motion
│   └── integration.md       # Packaging & syncing into Arcade-OS/local-repo (arcade-local)
├── packages/
│   ├── arcade-compositor/   # Wayfire config, arcade-session, desktop dock/icons, and lockscreen
│   ├── arcade-shell/        # Top bar, Spotlight launcher, Control Center, OSD modules
│   └── arcade-greeter/      # greetd + Quickshell login greeter experience
├── assets/
│   └── wallpapers/          # Default Candy wallpapers
└── scripts/
    ├── dev.sh               # All-in-one CLI: build | test | iso | status
    ├── build-repo.sh        # Package builder for arcade-local
    └── test-nested.sh       # Nested session runner
```

## Quick Start

```bash
# 1. Build packages into ../Arcade-OS/local-repo
./scripts/dev.sh build

# 2. Test session nested on your host
./scripts/dev.sh test

# 3. Build packages + full Arcade-OS ISO
./scripts/dev.sh iso
```
