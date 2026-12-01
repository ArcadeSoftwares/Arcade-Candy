# Arcade Crystal

**Arcade Crystal** is the custom Wayland desktop environment for **Arcade OS** — designed with an Apple-inspired, minimal **Liquid Glass** aesthetic on top of **Hyprland** (`wlr-layer-shell`).

> **New coding session / AI assistant?** Start by reading [PROGRESS.md](PROGRESS.md) — it holds the full project context, solved gotchas, and milestone checklist.

## Repository Structure

```text
Arcade-Crystal/
├── LICENSE                  # GPL-3.0-or-later
├── PROGRESS.md              # Session handoff, solved rules, and milestone tracker
├── docs/
│   ├── architecture.md      # Compositor, shell, greeter, and system portal stack
│   ├── design-system.md     # Liquid Glass tokens: colors, blur, radii, typography, motion
│   └── integration.md       # Packaging & syncing into Arcade-OS/local-repo (arcade-local)
├── packages/
│   ├── arcade-compositor/   # Hyprland wrapper, config, and arcade.desktop session
│   ├── arcade-shell/        # Top bar, dock, Spotlight launcher, Control Center, OSD
│   └── arcade-greeter/      # greetd + ReGreet Liquid Glass login experience
├── assets/
│   └── wallpapers/          # Default Crystal wallpapers
└── scripts/
    ├── dev.sh               # All-in-one CLI: build | test | iso | status
    ├── build-repo.sh        # Package builder for arcade-local
    └── test-nested.sh       # Nested Hyprland session runner
```

## Quick Start

```bash
# 1. Build packages into ../Arcade-OS/local-repo
./scripts/dev.sh build

# 2. Test Hyprland session nested on your host
./scripts/dev.sh test

# 3. Build packages + full Arcade-OS ISO
./scripts/dev.sh iso
```
