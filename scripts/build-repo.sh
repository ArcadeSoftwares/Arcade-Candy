#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CANDY_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
ARCADE_OS_REPO="${1:-${CANDY_DIR}/../Arcade-OS/local-repo}"

mkdir -p "${ARCADE_OS_REPO}"

for pkg_dir in "${CANDY_DIR}/packages/arcade-compositor" "${CANDY_DIR}/packages/arcade-greeter"; do
    echo "==> Building $(basename "${pkg_dir}")..."
    (
        cd "${pkg_dir}"
        makepkg -sf --noconfirm --nodeps
        cp -f ./*.pkg.tar.zst "${ARCADE_OS_REPO}/"
    )
done

if compgen -G "${CANDY_DIR}/local-packages/*.pkg.tar.zst" > /dev/null; then
    echo "==> Including extra packages from local-packages/..."
    cp -f "${CANDY_DIR}"/local-packages/*.pkg.tar.zst "${ARCADE_OS_REPO}/"
fi

echo "==> Updating arcade-local repository database..."
repo-add "${ARCADE_OS_REPO}/arcade-local.db.tar.gz" "${ARCADE_OS_REPO}"/*.pkg.tar.zst

echo "==> Done! Packages in ${ARCADE_OS_REPO}:"
ls -lh "${ARCADE_OS_REPO}"/*.pkg.tar.zst
