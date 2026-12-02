#!/usr/bin/env bash
#
# pkgmgr.sh — разово доустанавливает DNF/Flatpak в уже собранный rootfs
# и добавляет Flathub. После него запусти ./resume.sh для пересборки ISO.
#
set -euo pipefail
cd "$(dirname "$0")"

podman rm -f myos-pkgmgr >/dev/null 2>&1 || true

exec podman run --rm \
    --name myos-pkgmgr \
    -v "$PWD:/build:Z" \
    -w /build \
    fedora:44 \
    bash /build/pkgmgr-in-container.sh
