#!/usr/bin/env bash
#
# build.sh — хостовый запуск сборки cat_OS Live в rootless-контейнере.
# Ничего не требует от root: podman работает в user namespace.
#
set -euo pipefail
cd "$(dirname "$0")"

mkdir -p out

echo "==> Сборка cat_OS Live (Fedora 44 + LXQt, x86_64)"
echo "==> Лог: out/build.log"

podman rm -f myos-builder >/dev/null 2>&1 || true

exec podman run --rm \
    --name myos-builder \
    -e KEEP_BUILD="${KEEP_BUILD:-0}" \
    -v "$PWD:/build:Z" \
    -w /build \
    fedora:44 \
    bash /build/build-in-container.sh
