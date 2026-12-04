#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CANDY_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
WAYFIRE_CONF="${CANDY_DIR}/packages/arcade-compositor/etc/xdg/wayfire/wayfire.ini"

if ! command -v wayfire &>/dev/null; then
    echo "Error: wayfire is not installed on the host." >&2
    exit 1
fi

echo "==> Launching nested Wayfire with ${WAYFIRE_CONF}..."
exec wayfire -c "${WAYFIRE_CONF}"
