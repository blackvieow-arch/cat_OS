#!/usr/bin/env bash
#
# happ-snap.sh — доустанавливает Happ и snapd в готовый rootfs.
# После него — ./resume.sh.
#
set -euo pipefail
cd "$(dirname "$0")"

podman rm -f myos-happ >/dev/null 2>&1 || true

exec podman run --rm \
    --name myos-happ \
    -v "$PWD:/build:Z" \
    -w /build \
    fedora:44 \
    bash /build/happ-snap-in-container.sh
