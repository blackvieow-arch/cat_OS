#!/usr/bin/env bash
#
# build-in-container.sh — выполняется внутри fedora:44 (root в userns).
# Собирает rootfs, initramfs, squashfs и загрузочный ISO.
#
set -euo pipefail

ROOTFS=/build/rootfs
OUT=/build/out
BUILD=/build/build
RELEASE=44
LABEL=CAT_OS
ISO_NAME=cat_OS-live.iso

step() { echo; echo "========== $* =========="; }

step "Очистка"
rm -rf "$ROOTFS" "$BUILD"
mkdir -p "$ROOTFS" "$BUILD" "$OUT"
rm -f "$OUT/$ISO_NAME" "$OUT/$ISO_NAME.sha256"

step "Инструменты сборки"
dnf -y install --setopt=install_weak_deps=False --nogpgcheck \
    xorriso mtools cpio \
    grub2-tools-extra grub2-pc-modules grub2-efi-x64-modules grub2-common \
    grub2-efi-ia32-cdboot grub2-efi-x64 \
    squashfs-tools e2fsprogs zstd xz \
    dracut dracut-live \
    kernel kernel-modules \
    flatpak

# Fedora кладёт unicode.pf2 в /boot/grub2/fonts, а grub2-mkrescue ищет
# его в /usr/share/grub. Делаем симлинк.
mkdir -p /usr/share/grub
ln -sf /boot/grub2/fonts/unicode.pf2 /usr/share/grub/unicode.pf2

KVER=$(ls /lib/modules | sort -V | tail -1)
echo "Версия ядра сборщика: $KVER"

step "Проверка live-модуля dracut"
MODDIR=/usr/lib/dracut/modules.d/70dmsquash-live
ls "$MODDIR" >/dev/null
grep -q "LiveOS/rootfs.img" "$MODDIR/dmsquash-live-root.sh"
echo "dmsquash-live: OK (LiveOS/rootfs.img)"

step "Установка пакетов в rootfs"
PKGS=(
    # база
    systemd systemd-udev bash coreutils util-linux findutils grep sed gawk
    less nano vim-minimal which tree htop fastfetch tmux curl wget2
    tar gzip xz zstd bzip2 unzip file procps-ng psmisc iproute iputils
    NetworkManager NetworkManager-wifi NetworkManager-tui network-manager-applet
    dhcp-client wpa_supplicant wireless-regdb iw
    chrony ca-certificates
    sudo shadow-utils polkit bash-completion dbus-x11

    # файловые системы: ext4, NTFS, FAT/exFAT, XFS, Btrfs + авто-монтирование
    e2fsprogs ntfs-3g ntfsprogs dosfstools exfatprogs xfsprogs btrfs-progs
    gdisk parted udisks2

    # пакетные менеджеры: DNF (родной для Fedora) + Flatpak/Flathub + GUI
    dnf dnf-plugins-core fedora-release fedora-repos fedora-gpg-keys gnupg2
    flatpak fuse3 bubblewrap xdg-desktop-portal xdg-desktop-portal-lxqt
    dnfdragora snapd

    # нетбуки: Intel GMA 3150, звук, zram, батарея
    xorg-x11-drv-intel zram-generator brightnessctl tlp
    pipewire pipewire-pulseaudio pipewire-alsa wireplumber
    alsa-utils pavucontrol-qt

    # X11 + драйверы (VirtualBox/QEMU/реальное железо)
    xorg-x11-server-Xorg xorg-x11-drv-libinput xorg-x11-drv-evdev
    xorg-x11-drv-vmware xorg-x11-drv-qxl
    xorg-x11-fonts-misc dejavu-sans-fonts dejavu-sans-mono-fonts
    liberation-sans-fonts xrandr xset xorg-x11-xauth

    # LXQt
    lxqt-session lxqt-panel lxqt-runner lxqt-about lxqt-config
    lxqt-globalkeys lxqt-notificationd lxqt-policykit lxqt-powermanagement
    lxqt-qtplugin lxqt-themes
    pcmanfm-qt qterminal openbox featherpad lximage-qt

    # вход
    lightdm lightdm-gtk

    # Qt6 и оформление
    qt6-qtbase qt6-qtbase-gui qt6-qtsvg
    breeze-icon-theme adwaita-icon-theme hicolor-icon-theme
    xdg-utils desktop-file-utils shared-mime-info

    # локали
    glibc-langpack-en glibc-langpack-ru

    # браузеры
    firefox netsurf

    # live-режим и ядро
    dracut dracut-live kernel kernel-modules linux-firmware
)

dnf -y --installroot="$ROOTFS" --releasever="$RELEASE" --use-host-config \
    --nogpgcheck --setopt=tsflags=nodocs install "${PKGS[@]}"

RKVER=$(ls "$ROOTFS/lib/modules" | sort -V | tail -1)
echo "Версия ядра в rootfs: $RKVER"
if [ "$RKVER" != "$KVER" ]; then
    echo "!!! Ядро не совпало с ядром сборщика, ставлю точную версию"
    dnf -y --installroot="$ROOTFS" --releasever="$RELEASE" --use-host-config \
        --nogpgcheck --setopt=tsflags=nodocs \
        install "kernel-core-$KVER" "kernel-modules-$KVER" "kernel-modules-core-$KVER"
    RKVER=$(ls "$ROOTFS/lib/modules" | sort -V | tail -1)
    [ "$RKVER" = "$KVER" ] || { echo "Не удалось совместить ядро: $KVER vs $RKVER"; exit 1; }
fi

# чистим кэши, чтобы не тащить их в squashfs
dnf clean all >/dev/null 2>&1 || true
rm -rf "$ROOTFS/var/cache/dnf" "$ROOTFS/var/cache/PackageKit" \
       "$ROOTFS/var/log/journal" "$ROOTFS/var/lib/dnf" 2>/dev/null || true

step "Midori (AppImage Astian)"
MIDORI_URL="https://github.com/goastian/midori-desktop/releases/download/v11.9.1/Midori-11.9.1-x86_64.AppImage"
MIDORI_SHA="c369ea32a3a6caa2bf1d5e3bd1cdb34a49c7c305c021d99ed7b9ec0719df224c"
MIDORI_APP=/build/vendor/Midori.AppImage
if [ -f "$MIDORI_APP" ]; then
    echo "$MIDORI_SHA  $MIDORI_APP" | sha256sum -c -
else
    MIDORI_APP=/tmp/Midori.AppImage
    curl -fL --retry 3 -o "$MIDORI_APP" "$MIDORI_URL"
    echo "$MIDORI_SHA  $MIDORI_APP" | sha256sum -c -
fi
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
[ -x "$ROOTFS/opt/midori/AppRun" ] || { echo "Midori не распаковался"; exit 1; }

step "Happ Proxy (RPM)"
HAPP_RPM=/build/vendor/Happ.linux.x64.rpm
HAPP_SHA="4baf9066d7921cb8077d91a17fd0477c98376196113634fa1d841df26b7bd4f3"
[ -f "$HAPP_RPM" ] || { echo "Нет $HAPP_RPM"; exit 1; }
echo "$HAPP_SHA  $HAPP_RPM" | sha256sum -c -
dnf -y --installroot="$ROOTFS" --releasever="$RELEASE" --use-host-config \
    --nogpgcheck --setopt=tsflags=nodocs install "$HAPP_RPM"
[ -x "$ROOTFS/usr/bin/happ" ] || { echo "Happ не установился"; exit 1; }

# чистим кэши
rm -rf "$ROOTFS/var/cache/dnf" "$ROOTFS/var/lib/dnf" 2>/dev/null || true

step "Настройка системы"

install -Dm644 /build/config/os-release "$ROOTFS/usr/lib/os-release"
ln -sf ../usr/lib/os-release "$ROOTFS/etc/os-release"

install -Dm644 /build/config/hostname   "$ROOTFS/etc/hostname"
install -Dm644 /build/config/hosts      "$ROOTFS/etc/hosts"
install -Dm644 /build/config/issue      "$ROOTFS/etc/issue"
install -Dm644 /build/config/locale.conf "$ROOTFS/etc/locale.conf"
install -Dm644 /build/config/vconsole.conf "$ROOTFS/etc/vconsole.conf"
install -Dm644 /build/config/fstab      "$ROOTFS/etc/fstab"
install -Dm644 /build/config/selinux-config "$ROOTFS/etc/selinux/config"
install -Dm644 /build/config/lightdm-50-myos.conf \
    "$ROOTFS/etc/lightdm/lightdm.conf.d/50-myos.conf"
install -Dm644 /build/config/xorg-keyboard.conf \
    "$ROOTFS/etc/X11/xorg.conf.d/00-keyboard.conf"
install -Dm644 /build/config/xorg-intel.conf \
    "$ROOTFS/etc/X11/xorg.conf.d/20-intel.conf"
install -Dm644 /build/config/zram-generator.conf \
    "$ROOTFS/etc/systemd/zram-generator.conf"

# базовые скрипты и приветствие
cat /build/config/bashrc-extra >> "$ROOTFS/etc/bashrc"

install -Dm644 /build/config/wallpaper.svg \
    "$ROOTFS/usr/share/backgrounds/cat_OS-wallpaper.svg"
install -Dm644 /build/config/os-release \
    "$ROOTFS/usr/share/myos/os-release"
install -Dm755 /build/config/fastfetch.desktop \
    "$ROOTFS/usr/share/applications/fastfetch.desktop"
install -Dm755 /build/config/terminal.desktop \
    "$ROOTFS/usr/share/applications/myos-terminal.desktop"
install -Dm755 /build/config/lowram \
    "$ROOTFS/usr/local/bin/lowram"

# локальное время
ln -sf /usr/share/zoneinfo/UTC "$ROOTFS/etc/localtime"

# Не хардкодим DNS: NetworkManager/dhclient возьмут его из DHCP.
# Если нужен свой — задай в nmtui/nmcli или /etc/resolv.conf.
if [ -L "$ROOTFS/etc/resolv.conf" ] || [ ! -f "$ROOTFS/etc/resolv.conf" ]; then
    rm -f "$ROOTFS/etc/resolv.conf"
    printf '# DNS is managed by NetworkManager/dhclient\n' > "$ROOTFS/etc/resolv.conf"
fi

# machine-id
cat /proc/sys/kernel/random/uuid | tr -d '-' > "$ROOTFS/etc/machine-id"

# пользователь live
chroot "$ROOTFS" /usr/sbin/useradd -m -G wheel,video,render,input -s /bin/bash live
echo 'live:live' | chroot "$ROOTFS" /usr/sbin/chpasswd
install -Dm440 /build/config/sudoers-live "$ROOTFS/etc/sudoers.d/live"

# конфиги пользователя
mkdir -p "$ROOTFS/home/live/.config"
if [ -d "$ROOTFS/etc/xdg/lxqt" ]; then
    cp -a "$ROOTFS/etc/xdg/lxqt" "$ROOTFS/home/live/.config/"
fi
mkdir -p "$ROOTFS/home/live/.config/lxqt"
cat >> "$ROOTFS/home/live/.config/lxqt/lxqt.conf" <<'EOF'

[General]
icon_theme=breeze
style=Fusion
EOF

mkdir -p "$ROOTFS/home/live/.config/pcmanfm-qt/lxqt"
install -Dm644 /build/config/pcmanfm-qt-settings.conf \
    "$ROOTFS/home/live/.config/pcmanfm-qt/lxqt/settings.conf"

# bashrc/profile: useradd -m не всегда копирует skel в контейнере
if [ -f "$ROOTFS/etc/skel/.bashrc" ]; then
    cp "$ROOTFS/etc/skel/.bashrc" "$ROOTFS/home/live/.bashrc"
fi
if [ -f "$ROOTFS/etc/skel/.bash_profile" ]; then
    cp "$ROOTFS/etc/skel/.bash_profile" "$ROOTFS/home/live/.bash_profile"
fi

# быстрый запуск в панели LXQt: терминал, файлы, fastfetch
for f in "$ROOTFS/etc/xdg/lxqt/panel.conf" \
         "$ROOTFS/home/live/.config/lxqt/panel.conf"; do
    if [ -f "$f" ]; then
        sed -i '/^\[quicklaunch\]/,/^\[/ s/^alignment=Left$/alignment=Left\napps=qterminal,pcmanfm-qt,fastfetch/' "$f"
    fi
done

# горячие клавиши: Ctrl+Alt+T — терминал, Ctrl+Alt+E — файлы, Ctrl+Alt+F — fastfetch
install -Dm644 /build/config/globalkeyshortcuts.conf \
    "$ROOTFS/etc/xdg/lxqt/globalkeyshortcuts.conf"
install -Dm644 /build/config/globalkeyshortcuts.conf \
    "$ROOTFS/home/live/.config/lxqt/globalkeyshortcuts.conf"

# ярлыки на рабочем столе: оставляем только Welcome.txt
mkdir -p "$ROOTFS/home/live/Desktop"
install -Dm644 /build/config/welcome.txt \
    "$ROOTFS/home/live/Desktop/Welcome.txt"

LUID=$(awk -F: '$1=="live"{print $3}' "$ROOTFS/etc/passwd")
LGID=$(awk -F: '$1=="live"{print $4}' "$ROOTFS/etc/passwd")
chown -R "$LUID:$LGID" "$ROOTFS/home/live"

step "Сервисы systemd"
systemctl --root="$ROOTFS" enable NetworkManager lightdm udisks2 chronyd tlp
systemctl --root="$ROOTFS" enable snapd.socket snapd.seeded.service 2>/dev/null || true
systemctl --root="$ROOTFS" enable happd.service 2>/dev/null || true
systemctl --root="$ROOTFS" set-default graphical.target
systemctl --root="$ROOTFS" mask systemd-firstboot.service >/dev/null 2>&1 || true

# snapd и tun для Happ
ln -sf /var/lib/snapd/snap "$ROOTFS/snap"
mkdir -p "$ROOTFS/etc/modules-load.d"
echo tun > "$ROOTFS/etc/modules-load.d/happ.conf"

step "DNF: репозитории Fedora 44"
mkdir -p "$ROOTFS/etc/dnf/vars"
printf '44\n' > "$ROOTFS/etc/dnf/vars/releasever"

step "Flatpak: Flathub"
mkdir -p "$ROOTFS/var/lib/flatpak" /etc/flatpak/installations.d
cat > /etc/flatpak/installations.d/rootfs.conf <<EOF
[Installation "rootfs"]
Path=$ROOTFS/var/lib/flatpak
EOF
flatpak remote-add --installation=rootfs --if-not-exists \
    flathub /build/config/flathub.flatpakrepo

step "initramfs (dmsquash-live)"
DRIVERS="squashfs overlay loop dm_mod sr_mod cdrom isofs usb-storage uas ahci ata_piix sd_mod virtio_blk virtio_pci virtio_scsi virtio_net"
dracut --force --no-hostonly --no-hostonly-cmdline \
    --add "dmsquash-live" \
    --add-drivers "$DRIVERS" \
    --kver "$KVER" \
    "$BUILD/initrd.img"

if [ -f "/boot/vmlinuz-$KVER" ]; then
    cp "/boot/vmlinuz-$KVER" "$BUILD/vmlinuz"
else
    cp "/lib/modules/$KVER/vmlinuz" "$BUILD/vmlinuz"
fi

INITRD_LIST=$(lsinitrd "$BUILD/initrd.img")
case "$INITRD_LIST" in
    *dmsquash-live*) ;;
    *) echo "В initramfs нет dmsquash-live"; exit 1 ;;
esac
echo "initramfs: $(du -h "$BUILD/initrd.img" | cut -f1)"

step "Образ rootfs (ext4) и squashfs"
USED_KB=$(du -sk "$ROOTFS" | awk '{print $1}')
IMG_KB=$(( USED_KB + USED_KB / 5 + 262144 ))
echo "rootfs занято: $((USED_KB/1024)) МиБ, образ: $((IMG_KB/1024)) МиБ"

truncate -s "${IMG_KB}K" "$BUILD/rootfs.img"
mke2fs -q -t ext4 -m 0 -O ^has_journal -d "$ROOTFS" -F "$BUILD/rootfs.img"

mkdir -p "$BUILD/liveos/LiveOS"
mv "$BUILD/rootfs.img" "$BUILD/liveos/LiveOS/rootfs.img"

mksquashfs "$BUILD/liveos" "$BUILD/squashfs.img" \
    -noappend -comp zstd -processors 2 -mem 512M

step "Сборка ISO"
ISO="$BUILD/iso"
mkdir -p "$ISO/boot/grub" "$ISO/boot/grub2" \
         "$ISO/images/pxeboot" "$ISO/LiveOS"

cp "$BUILD/vmlinuz"         "$ISO/images/pxeboot/vmlinuz"
cp "$BUILD/initrd.img"      "$ISO/images/pxeboot/initrd.img"
cp "$BUILD/squashfs.img"    "$ISO/LiveOS/squashfs.img"
cp /build/config/grub.cfg   "$ISO/boot/grub/grub.cfg"
cp /build/config/grub.cfg   "$ISO/boot/grub2/grub.cfg"

grub2-mkrescue -o "$OUT/$ISO_NAME" "$ISO" -- -volid "$LABEL"

step "Готово"
ls -lh "$OUT/$ISO_NAME"
( cd "$OUT" && sha256sum "$ISO_NAME" | tee "$ISO_NAME.sha256" )

# освобождаем промежуточные гигабайты, оставляем только ISO
if [ "${KEEP_BUILD:-0}" != "1" ]; then
    rm -rf "$ROOTFS" "$BUILD"
fi
