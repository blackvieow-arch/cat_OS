#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

podman rm -f myos-resume >/dev/null 2>&1 || true

exec podman run --rm \
    --name myos-resume \
    -v "$PWD:/build:Z" \
    -w /build \
    fedora:44 \
    bash /build/resume-in-container.sh
