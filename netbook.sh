#!/usr/bin/env bash
#
# netbook.sh — добавляет в готовый rootfs пакеты для старых нетбуков
# (Intel GMA 3150, звук, zram, TLP). После него — ./resume.sh.
#
set -euo pipefail
cd "$(dirname "$0")"

podman rm -f myos-netbook >/dev/null 2>&1 || true

exec podman run --rm \
    --name myos-netbook \
    -v "$PWD:/build:Z" \
    -w /build \
    fedora:44 \
    bash /build/netbook-in-container.sh
