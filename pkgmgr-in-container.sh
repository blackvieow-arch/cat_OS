#!/usr/bin/env bash
set -euo pipefail

ROOTFS=/build/rootfs
step() { echo; echo "========== $* =========="; }

[ -d "$ROOTFS/usr" ] || { echo "Нет rootfs — сначала ./build.sh"; exit 1; }

step "Flatpak в сборщике (для настройки системного репозитория)"
dnf -y install --setopt=install_weak_deps=False --nogpgcheck flatpak

step "DNF + Flatpak + GUI в rootfs"
dnf -y --installroot="$ROOTFS" --releasever=44 --use-host-config --nogpgcheck \
    --setopt=tsflags=nodocs install \
    dnf dnf-plugins-core fedora-release fedora-repos fedora-gpg-keys gnupg2 \
    flatpak fuse3 bubblewrap \
    xdg-desktop-portal xdg-desktop-portal-lxqt \
    dnfdragora

step "releasever=44 и возврат брендинга cat_OS"
mkdir -p "$ROOTFS/etc/dnf/vars"
printf '44\n' > "$ROOTFS/etc/dnf/vars/releasever"

install -Dm644 /build/config/os-release "$ROOTFS/usr/lib/os-release"
ln -sf ../usr/lib/os-release "$ROOTFS/etc/os-release"
install -Dm644 /build/config/issue    "$ROOTFS/etc/issue"
install -Dm644 /build/config/hostname "$ROOTFS/etc/hostname"
install -Dm644 /build/config/hosts    "$ROOTFS/etc/hosts"

step "Flathub как system-remote"
mkdir -p "$ROOTFS/var/lib/flatpak" /etc/flatpak/installations.d
cat > /etc/flatpak/installations.d/rootfs.conf <<EOF
[Installation "rootfs"]
Path=$ROOTFS/var/lib/flatpak
EOF

flatpak remote-add --installation=rootfs --if-not-exists \
    flathub /build/config/flathub.flatpakrepo
flatpak remotes --installation=rootfs

step "Проверка DNF"
dnf --installroot="$ROOTFS" --releasever=44 repolist 2>&1 | head -12 || true

step "Версии"
chroot "$ROOTFS" /usr/bin/dnf --version 2>&1 | head -3 || true
chroot "$ROOTFS" /usr/bin/flatpak --version 2>&1 | head -3 || true

step "Готово"
