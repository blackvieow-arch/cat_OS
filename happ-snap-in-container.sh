#!/usr/bin/env bash
set -euo pipefail

ROOTFS=/build/rootfs
HAPP_RPM=/build/vendor/Happ.linux.x64.rpm
HAPP_SHA="4baf9066d7921cb8077d91a17fd0477c98376196113634fa1d841df26b7bd4f3"
step() { echo; echo "========== $* =========="; }

[ -d "$ROOTFS/usr" ] || { echo "Нет rootfs — сначала ./build.sh"; exit 1; }
[ -f "$HAPP_RPM" ] || { echo "Нет $HAPP_RPM"; exit 1; }
echo "$HAPP_SHA  $HAPP_RPM" | sha256sum -c -

step "snapd"
dnf -y --installroot="$ROOTFS" --releasever=44 --use-host-config --nogpgcheck \
    --setopt=tsflags=nodocs install snapd

step "Happ Proxy (RPM)"
dnf -y --installroot="$ROOTFS" --releasever=44 --use-host-config --nogpgcheck \
    --setopt=tsflags=nodocs install "$HAPP_RPM"

step "Сервисы и /snap"
mkdir -p "$ROOTFS/etc/modules-load.d"
echo tun > "$ROOTFS/etc/modules-load.d/happ.conf"

systemctl --root="$ROOTFS" enable happd.service 2>/dev/null || true
systemctl --root="$ROOTFS" enable snapd.socket snapd.seeded.service 2>/dev/null || true
ln -sf /var/lib/snapd/snap "$ROOTFS/snap"

install -Dm644 /build/config/issue "$ROOTFS/etc/issue"

step "Проверка"
for f in /usr/bin/snap /usr/bin/happ /usr/share/applications/Happ.desktop /opt/happ/bin/happd; do
    if [ -L "$ROOTFS$f" ] || [ -e "$ROOTFS$f" ]; then
        echo "OK  $f"
    else
        echo "НЕТ $f"
    fi
done
[ -L "$ROOTFS/snap" ] && echo "OK  /snap -> $(readlink "$ROOTFS/snap")"

rm -rf "$ROOTFS/var/cache/dnf" "$ROOTFS/var/lib/dnf" 2>/dev/null || true
echo
echo "Готово."
