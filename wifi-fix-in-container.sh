#!/usr/bin/env bash
set -euo pipefail

ROOTFS=/build/rootfs
step() { echo; echo "========== $* =========="; }

[ -d "$ROOTFS/usr" ] || { echo "Нет rootfs — сначала ./build.sh"; exit 1; }

step "NetworkManager-wifi + nmtui + applet"
dnf -y --installroot="$ROOTFS" --releasever=44 --use-host-config --nogpgcheck \
    --setopt=tsflags=nodocs install \
    NetworkManager-wifi NetworkManager-tui network-manager-applet \
    wireless-regdb iw

step "Проверка плагина"
find "$ROOTFS/usr/lib64/NetworkManager" -iname '*wifi*' 2>/dev/null || true
find "$ROOTFS/usr/lib/NetworkManager" -iname '*wifi*' 2>/dev/null || true

step "Готово"
