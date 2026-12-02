#!/usr/bin/env bash
#
# wifi-fix.sh — добавляет NetworkManager-wifi и клиенты в готовый rootfs.
# После него — ./resume.sh для пересборки ISO.
#
set -euo pipefail
cd "$(dirname "$0")"

podman rm -f myos-wifi >/dev/null 2>&1 || true

exec podman run --rm \
    --name myos-wifi \
    -v "$PWD:/build:Z" \
    -w /build \
    fedora:44 \
    bash /build/wifi-fix-in-container.sh
