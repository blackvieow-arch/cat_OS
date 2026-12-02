#!/usr/bin/env bash
set -euo pipefail

ROOTFS=/build/rootfs
step() { echo; echo "========== $* =========="; }

[ -d "$ROOTFS/usr" ] || { echo "Нет rootfs — сначала ./build.sh"; exit 1; }

step "Пакеты для нетбука"
dnf -y --installroot="$ROOTFS" --releasever=44 --use-host-config --nogpgcheck \
    --setopt=tsflags=nodocs install \
    xorg-x11-drv-intel zram-generator brightnessctl tlp \
    pipewire pipewire-pulseaudio pipewire-alsa wireplumber \
    alsa-utils pavucontrol-qt

step "Intel GMA 3150: драйвер intel только для i915"
install -Dm644 /build/config/xorg-intel.conf \
    "$ROOTFS/etc/X11/xorg.conf.d/20-intel.conf"

step "zram (сжатый swap в RAM)"
install -Dm644 /build/config/zram-generator.conf \
    "$ROOTFS/etc/systemd/zram-generator.conf"

step "TLP (питание/батарея)"
systemctl --root="$ROOTFS" enable tlp.service >/dev/null 2>&1 || true

step "Готово"
