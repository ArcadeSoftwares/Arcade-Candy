#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CANDY_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
ARCADE_OS_DIR="${CANDY_DIR}/../Arcade-OS"
REPO_DIR="${ARCADE_OS_DIR}/local-repo"

usage() {
    cat <<EOF
Arcade Candy Automation CLI

Usage: ./scripts/dev.sh <command>

Commands:
  build      Build all Arcade Candy packages and update Arcade-OS/local-repo
  test       Launch a nested Hyprland session for fast local testing
  hotreload  Build Candy packages, then run Arcade-OS/build.sh --hotreload (~60s)
  iso        Build Candy packages, then run Arcade-OS/build.sh --clean
  status     Show git status and packages currently in arcade-local
EOF
}

cmd_build() {
    mkdir -p "${REPO_DIR}"
    # Remove old Candy package tarballs before building fresh ones
    rm -f "${REPO_DIR}"/arcade-compositor-*.pkg.tar.zst \
          "${REPO_DIR}"/arcade-greeter-*.pkg.tar.zst

    for pkg_dir in "${CANDY_DIR}"/packages/*; do
        [[ -f "${pkg_dir}/PKGBUILD" ]] || continue
        echo "==> Building $(basename "${pkg_dir}")..."
        (
            cd "${pkg_dir}"
            rm -f ./*.pkg.tar.zst
            makepkg -sf --noconfirm --nodeps
            cp -f ./*.pkg.tar.zst "${REPO_DIR}/"
        )
    done

    if compgen -G "${CANDY_DIR}/local-packages/*.pkg.tar.zst" > /dev/null; then
        echo "==> Including extra packages from local-packages/..."
        cp -f "${CANDY_DIR}"/local-packages/*.pkg.tar.zst "${REPO_DIR}/"
    fi

    echo "==> Rebuilding arcade-local database..."
    rm -f "${REPO_DIR}"/arcade-local.db* "${REPO_DIR}"/arcade-local.files*
    repo-add "${REPO_DIR}/arcade-local.db.tar.gz" "${REPO_DIR}"/*.pkg.tar.zst
    echo "==> Build complete."
}

cmd_hotreload() {
    cmd_build
    echo "==> Hot-reloading Arcade-OS ISO..."
    cd "${ARCADE_OS_DIR}"
    exec ./build.sh --hotreload
}

cmd_iso() {
    cmd_build
    echo "==> Building Arcade-OS ISO..."
    cd "${ARCADE_OS_DIR}"
    exec ./build.sh --clean
}

cmd_status() {
    echo "==> Arcade-Candy git status:"
    git -C "${CANDY_DIR}" status -s
    echo ""
    echo "==> Packages in ${REPO_DIR}:"
    ls -lh "${REPO_DIR}"/*.pkg.tar.zst 2>/dev/null || echo "  (none)"
}

case "${1:-}" in
    build)     cmd_build ;;
    test)      exec "${SCRIPT_DIR}/test-nested.sh" ;;
    hotreload) cmd_hotreload ;;
    iso)       cmd_iso ;;
    status) cmd_status ;;
    *)      usage; exit 1 ;;
esac
