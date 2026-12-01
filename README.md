# Arcade Crystal

**Arcade Crystal** is the custom Wayland desktop environment for **Arcade OS** — designed with an Apple-inspired, minimal **Liquid Glass** aesthetic on top of **Hyprland** (`wlr-layer-shell`).

## Repository Structure

```text
Arcade-Crystal/
├── docs/
│   ├── architecture.md      # Compositor, shell, greeter, and system portal stack
│   ├── design-system.md     # Liquid Glass tokens: colors, blur, radii, typography, motion
│   └── integration.md       # Packaging & syncing into Arcade-OS/local-repo (arcade-local)
├── packages/
│   ├── arcade-compositor/   # Hyprland wrapper, config, and arcade.desktop session
│   ├── arcade-shell/        # Top bar, dock, Spotlight launcher, Control Center, OSD
│   └── arcade-greeter/      # greetd login experience and /etc/greetd/config.toml
├── assets/
│   └── wallpapers/          # Default Crystal wallpapers
└── scripts/                 # Build-to-repo and nested-session test helpers
```

## Quick Start

1. Read [docs/architecture.md](docs/architecture.md) and [docs/design-system.md](docs/design-system.md).
2. Build packages into `../Arcade-OS/local-repo` (`arcade-local`) following [docs/integration.md](docs/integration.md).
3. Test UI changes locally in a nested Wayland session before rebuilding the full `Arcade-OS` ISO.
# Arcade-Crystal
