# Arcade Crystal

**Arcade Crystal** is the custom Wayland desktop environment for **Arcade OS** — combining a **Wayfire** stacking Wayland desktop with **Quickshell** (`wlr-layer-shell` + `ext-session-lock-v1`) and a theme-aware macOS-inspired interface.

> **New coding session / AI assistant?** Start by reading [PROGRESS.md](PROGRESS.md) — it holds the full project context, solved gotchas, and milestone checklist.

## Key Components

- **Desktop Session (`arcade-compositor`)**:
  - **Wayfire** stacking Wayland compositor (`Arcade Crystal`) with native floating windows, drag-to-resize borders, Apple Magic Lamp (`magiclamp`) minimize/restore animations, zoom open/close animations, and native titlebar minimize/maximize/close (`-`, `□`, `×`).
  - **Desktop Icons** (`~/Desktop`) rendered on the background layer with double-click launch via `xdg-open` / `gtk-launch`.
  - **Floating App-Icon Dock** powered by Quickshell `ToplevelManager` for launching pinned apps, minimizing/restoring windows, and scroll-wheel icon resizing (`30px`–`56px`).
  - **Screen Lock** (`WlSessionLock` + PAM) with smooth macOS-style lock/unlock transitions, random Unsplash wallpapers with local fallback, live MPRIS media controls, and theme-aware `8px` liquid-edge frame.
- **Login Greeter (`arcade-greeter`)**:
  - **greetd + Quickshell** login screen with liquid-edge outer border, expanding status dock (Wi-Fi, Bluetooth, Volume, Battery, Date/Time), bottom liquid-expanding action dock, dynamic session discovery, and user picker.

## Repository Structure

```text
Arcade-Crystal/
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
│   └── wallpapers/          # Default Crystal wallpapers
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
