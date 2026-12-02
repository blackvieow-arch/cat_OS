#!/usr/bin/env bash
#
# write-usb.sh — безопасная запись cat_OS Live на USB.
# Запускать: sudo ./write-usb.sh /dev/sdX
#
set -euo pipefail
cd "$(dirname "$0")"

ISO="$PWD/out/cat_OS-live.iso"
DEV="${1:-}"

[ -f "$ISO" ] || { echo "Нет $ISO — сначала собери ISO"; exit 1; }
[ -n "$DEV" ] || { echo "Использование: sudo $0 /dev/sdX"; exit 1; }
[ -b "$DEV" ] || { echo "$DEV — это не блочное устройство"; exit 1; }

TRAN=$(lsblk -ndo TRAN "$DEV" | tr -d ' ')
TYPE=$(lsblk -ndo TYPE "$DEV" | tr -d ' ')
MODEL=$(lsblk -ndo MODEL "$DEV" | sed 's/ *$//')
SIZE=$(lsblk -ndo SIZE "$DEV" | tr -d ' ')

ROOT_SRC=$(findmnt -n -o SOURCE / | sed 's/\[.*//')
ROOT_DISK=$(lsblk -no PKNAME "$ROOT_SRC" 2>/dev/null | head -1 || true)

echo "Устройство : $DEV"
echo "Модель     : $MODEL"
echo "Размер     : $SIZE"
echo "Тип/шина   : $TYPE / $TRAN"
echo

[ "$TYPE" = "disk" ] || { echo "ОСТАНОВЛЕНО: это не целый диск"; exit 1; }
[ "$TRAN" = "usb" ] || { echo "ОСТАНОВЛЕНО: шина не USB (TRAN=$TRAN)"; exit 1; }
if [ -n "$ROOT_DISK" ] && [ "/dev/$ROOT_DISK" = "$DEV" ]; then
    echo "ОСТАНОВЛЕНО: это диск, на котором стоит система!"
    exit 1
fi

ISO_SIZE=$(stat -c %s "$ISO")
DEV_SIZE=$(blockdev --getsize64 "$DEV")
[ "$DEV_SIZE" -ge "$ISO_SIZE" ] || {
    echo "ОСТАНОВЛЕНО: флешка меньше ISO ($SIZE < $(numfmt --to=iec "$ISO_SIZE"))"
    exit 1
}

echo "ВСЁ на $DEV будет стёрто."
read -r -p "Напиши YES для продолжения: " ans
[ "$ans" = "YES" ] || { echo "Отменено"; exit 1; }

# Размонтировать разделы флешки, если смонтированы
while read -r part; do
    [ "$part" = "$DEV" ] && continue
    umount "$part" 2>/dev/null || true
done < <(lsblk -lnpo NAME "$DEV")

echo "Пишу $ISO -> $DEV ..."
dd if="$ISO" of="$DEV" bs=4M status=progress oflag=sync conv=fsync
sync
echo
echo "Готово. Можно вынимать флешку."
