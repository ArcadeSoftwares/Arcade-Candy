#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CANDY_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
WAYFIRE_CONF="${CANDY_DIR}/packages/arcade-compositor/etc/xdg/wayfire/wayfire.ini"
HYPR_CONF="${CANDY_DIR}/packages/arcade-compositor/etc/xdg/hypr/hyprland.lua"

if command -v wayfire &>/dev/null; then
    echo "==> Launching nested Wayfire with ${WAYFIRE_CONF}..."
    exec wayfire -c "${WAYFIRE_CONF}"
elif command -v start-hyprland &>/dev/null; then
    echo "==> Launching nested Hyprland with ${HYPR_CONF}..."
    exec start-hyprland -- --config "${HYPR_CONF}"
else
    echo "Error: Neither wayfire nor start-hyprland is installed on the host." >&2
    exit 1
fi
