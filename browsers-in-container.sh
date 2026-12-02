#!/usr/bin/env bash
set -euo pipefail

ROOTFS=/build/rootfs
MIDORI_APP=/build/vendor/Midori.AppImage
MIDORI_SHA="c369ea32a3a6caa2bf1d5e3bd1cdb34a49c7c305c021d99ed7b9ec0719df224c"
step() { echo; echo "========== $* =========="; }

[ -d "$ROOTFS/usr" ] || { echo "Нет rootfs — сначала ./build.sh"; exit 1; }
[ -f "$MIDORI_APP" ] || { echo "Нет $MIDORI_APP"; exit 1; }
echo "$MIDORI_SHA  $MIDORI_APP" | sha256sum -c -

step "Firefox + Netsurf"
dnf -y --installroot="$ROOTFS" --releasever=44 --use-host-config --nogpgcheck \
    --setopt=tsflags=nodocs install firefox netsurf

step "Midori (AppImage Astian)"
chmod +x "$MIDORI_APP"
cd /tmp
rm -rf squashfs-root
"$MIDORI_APP" --appimage-extract >/dev/null
[ -x /tmp/squashfs-root/AppRun ] || { echo "AppRun не найден"; exit 1; }

rm -rf "$ROOTFS/opt/midori"
mkdir -p "$ROOTFS/opt" "$ROOTFS/usr/local/bin" "$ROOTFS/usr/share/applications"
mv /tmp/squashfs-root "$ROOTFS/opt/midori"

printf '#!/bin/sh\nexec /opt/midori/AppRun "$@"\n' > "$ROOTFS/usr/local/bin/midori"
chmod 755 "$ROOTFS/usr/local/bin/midori"

if [ -f "$ROOTFS/opt/midori/midori.desktop" ]; then
    sed 's|^Exec=.*|Exec=/usr/local/bin/midori %U|' \
        "$ROOTFS/opt/midori/midori.desktop" \
        > "$ROOTFS/usr/share/applications/midori.desktop"
fi
if [ -f "$ROOTFS/opt/midori/midori.png" ]; then
    install -Dm644 "$ROOTFS/opt/midori/midori.png" \
        "$ROOTFS/usr/share/icons/hicolor/256x256/apps/midori.png"
fi

step "lowram + брендинг cat_OS + DNS без хардкода"
install -Dm755 /build/config/lowram "$ROOTFS/usr/local/bin/lowram"

install -Dm644 /build/config/os-release "$ROOTFS/usr/lib/os-release"
ln -sf ../usr/lib/os-release "$ROOTFS/etc/os-release"
install -Dm644 /build/config/hostname "$ROOTFS/etc/hostname"
install -Dm644 /build/config/hosts "$ROOTFS/etc/hosts"
install -Dm644 /build/config/issue "$ROOTFS/etc/issue"
install -Dm644 /build/config/wallpaper.svg \
    "$ROOTFS/usr/share/backgrounds/cat_OS-wallpaper.svg"
install -Dm644 /build/config/pcmanfm-qt-settings.conf \
    "$ROOTFS/home/live/.config/pcmanfm-qt/lxqt/settings.conf"
chown 1000:1000 "$ROOTFS/home/live/.config/pcmanfm-qt/lxqt/settings.conf"

install -Dm644 /build/config/welcome.txt \
    "$ROOTFS/home/live/Desktop/Welcome.txt"
chown 1000:1000 "$ROOTFS/home/live/Desktop/Welcome.txt"
rm -f "$ROOTFS/usr/share/backgrounds/myos-wallpaper.svg"

printf '# DNS is managed by NetworkManager/dhclient\n' > "$ROOTFS/etc/resolv.conf"

step "Проверка"
for b in /usr/bin/firefox /usr/local/bin/midori /usr/bin/netsurf; do
    [ -x "$ROOTFS$b" ] && echo "OK  $b" || echo "НЕТ $b"
done
[ -x "$ROOTFS/opt/midori/AppRun" ] && echo "OK  /opt/midori/AppRun"
ls "$ROOTFS/usr/share/applications" | grep -iE 'firefox|midori|netsurf' || true

rm -rf "$ROOTFS/var/cache/dnf" "$ROOTFS/var/lib/dnf" 2>/dev/null || true
echo
echo "Готово."
