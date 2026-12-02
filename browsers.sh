#!/usr/bin/env bash
#
# browsers.sh — доустанавливает Firefox, Midori и Netsurf в готовый rootfs.
# После него — ./resume.sh.
#
set -euo pipefail
cd "$(dirname "$0")"

podman rm -f myos-browsers >/dev/null 2>&1 || true

exec podman run --rm \
    --name myos-browsers \
    -v "$PWD:/build:Z" \
    -w /build \
    fedora:44 \
    bash /build/browsers-in-container.sh
