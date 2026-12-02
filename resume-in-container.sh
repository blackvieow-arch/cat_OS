#!/usr/bin/env bash
#
# resume-in-container.sh — продолжает сборку с готового rootfs и initramfs.
#
set -euo pipefail

ROOTFS=/build/rootfs
BUILD=/build/build
OUT=/build/out
LABEL=CAT_OS
ISO_NAME=cat_OS-live.iso

step() { echo; echo "========== $* =========="; }

[ -d "$ROOTFS/usr" ]      || { echo "Нет rootfs"; exit 1; }
[ -f "$BUILD/initrd.img" ] || { echo "Нет initrd.img"; exit 1; }
[ -f "$BUILD/vmlinuz" ]    || { echo "Нет vmlinuz"; exit 1; }

step "Инструменты"
dnf -y install --setopt=install_weak_deps=False --nogpgcheck \
    xorriso mtools zstd xz \
    grub2-tools-extra grub2-pc-modules grub2-efi-x64-modules grub2-common \
    grub2-efi-ia32-cdboot grub2-efi-x64 \
    squashfs-tools e2fsprogs

mkdir -p /usr/share/grub
ln -sf /boot/grub2/fonts/unicode.pf2 /usr/share/grub/unicode.pf2

step "Проверка initramfs"
INITRD_LIST=$(lsinitrd "$BUILD/initrd.img")
case "$INITRD_LIST" in
    *dmsquash-live*) echo "dmsquash-live в initramfs: OK" ;;
    *) echo "В initramfs нет dmsquash-live"; exit 1 ;;
esac

step "ext4-образ и squashfs"
rm -f "$BUILD/rootfs.img" "$BUILD/squashfs.img"
rm -rf "$BUILD/liveos" "$BUILD/iso"
rm -f "$OUT/$ISO_NAME" "$OUT/$ISO_NAME.sha256"

USED_KB=$(du -sk "$ROOTFS" | awk '{print $1}')
IMG_KB=$(( USED_KB + USED_KB / 5 + 262144 ))
echo "rootfs занято: $((USED_KB/1024)) МиБ, образ: $((IMG_KB/1024)) МиБ"

truncate -s "${IMG_KB}K" "$BUILD/rootfs.img"
mke2fs -q -t ext4 -m 0 -O ^has_journal -d "$ROOTFS" -F "$BUILD/rootfs.img"

mkdir -p "$BUILD/liveos/LiveOS"
mv "$BUILD/rootfs.img" "$BUILD/liveos/LiveOS/rootfs.img"

mksquashfs "$BUILD/liveos" "$BUILD/squashfs.img" \
    -noappend -comp zstd -processors 2 -mem 512M

# освобождаем образ rootfs до сборки ISO
rm -rf "$BUILD/liveos"

step "Сборка ISO"
ISO="$BUILD/iso"
rm -rf "$ISO"
mkdir -p "$ISO/boot/grub" "$ISO/boot/grub2" \
         "$ISO/images/pxeboot" "$ISO/LiveOS"

cp "$BUILD/vmlinuz"      "$ISO/images/pxeboot/vmlinuz"
cp "$BUILD/initrd.img"   "$ISO/images/pxeboot/initrd.img"
cp "$BUILD/squashfs.img" "$ISO/LiveOS/squashfs.img"
cp /build/config/grub.cfg "$ISO/boot/grub/grub.cfg"
cp /build/config/grub.cfg "$ISO/boot/grub2/grub.cfg"

rm -f "$OUT/$ISO_NAME" "$OUT/$ISO_NAME.sha256"
grub2-mkrescue -o "$OUT/$ISO_NAME" "$ISO" -- -volid "$LABEL"

# копия squashfs в $ISO больше не нужна
rm -rf "$ISO"

step "Готово"
ls -lh "$OUT/$ISO_NAME"
( cd "$OUT" && sha256sum "$ISO_NAME" | tee "$ISO_NAME.sha256" )
