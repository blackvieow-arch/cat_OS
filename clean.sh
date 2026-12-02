#!/usr/bin/env bash
#
# clean.sh — удаляет промежуточные rootfs/build, ISO в out/ остаётся.
#
set -euo pipefail
cd "$(dirname "$0")"

rm -rf rootfs build
podman rm -f myos-builder myos-resume >/dev/null 2>&1 || true

echo "Удалены rootfs/ и build/. ISO в out/ не тронут."
