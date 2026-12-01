#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CRYSTAL_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
CONF="${CRYSTAL_DIR}/packages/arcade-compositor/etc/xdg/hypr/hyprland.lua"

if ! command -v start-hyprland &>/dev/null; then
    echo "Error: start-hyprland is not installed on the host." >&2
    exit 1
fi

echo "==> Launching nested Hyprland with ${CONF}..."
exec start-hyprland -- --config "${CONF}"
