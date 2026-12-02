#!/usr/bin/env bash
#
# setup-persistence.sh — создаёт раздел cat_OS-Persist на флешке с cat_OS.
# Запускать ПОСЛЕ записи ISO: sudo ./setup-persistence.sh /dev/sdb
#
# Раздел делается в свободном месте после ISO, форматируется ext4,
# на нём создаются каталоги overlay/ и ovlwork/ для dracut.
#
set -euo pipefail

DEV="${1:-}"
[ -n "$DEV" ] || { echo "Использование: sudo $0 /dev/sdX"; exit 1; }
[ -b "$DEV" ] || { echo "$DEV — не блочное устройство"; exit 1; }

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
    echo "ОСТАНОВЛЕНО: это системный диск!"
    exit 1
fi

# Уже есть раздел persistence?
EXISTING=$(blkid -L cat_OS-Persist 2>/dev/null || true)
if [ -n "$EXISTING" ]; then
    echo "Раздел cat_OS-Persist уже существует: $EXISTING"
    echo "Ничего делать не нужно."
    exit 0
fi

# Проверим, что на флешке именно cat_OS (insensitive к stale udev)
if ! lsblk -f "$DEV" 2>/dev/null | grep -q "CAT_OS"; then
    echo "ОСТАНОВЛЕНО: на $DEV не видно метки CAT_OS."
    echo "Сначала перезапиши новый ISO, вынь/вставь флешку и проверь:"
    echo "  lsblk -f $DEV"
    exit 1
fi

echo "Текущая разметка:"
lsblk -o NAME,SIZE,TYPE,FSTYPE,LABEL,MOUNTPOINT "$DEV"
echo
echo "Будет создан новый раздел в свободном месте (с 1500 MiB до конца)."
echo "Существующие разделы ISO не затрагиваются."
read -r -p "Напиши YES для продолжения: " ans
[ "$ans" = "YES" ] || { echo "Отменено"; exit 1; }

echo
echo "==> Создаю раздел через fdisk..."
# n -> номер раздела (по умолчанию 5) -> первый сектор (по умолчанию) ->
# последний сектор (до конца) -> тип (по умолчанию Linux) -> w
# --wipe=never чтобы не спотыкаться о старые подписи в свободном месте.
if ! printf 'n\n\n\n\nw\n' | fdisk --wipe=never "$DEV"; then
    echo
    echo "fdisk не смог. Сделай вручную:"
    echo "  sudo fdisk $DEV   # n -> Enter -> Enter -> Enter -> Enter -> w"
    echo "Затем: sudo ./setup-persistence.sh $DEV"
    exit 1
fi

partx -u "$DEV" 2>/dev/null || true
udevadm settle 2>/dev/null || sleep 1

PART=$(lsblk -lnpo NAME "$DEV" | tail -1)
[ -b "$PART" ] || { echo "Не нашёл новый раздел"; exit 1; }
echo "Новый раздел: $PART"

echo "==> Форматирую ext4 с меткой cat_OS-Persist..."
mkfs.ext4 -F -L cat_OS-Persist "$PART"

MNT=$(mktemp -d)
mount "$PART" "$MNT"
mkdir -p "$MNT/overlay" "$MNT/ovlwork"
sync
umount "$MNT"
rmdir "$MNT"

echo
echo "Готово."
echo "Раздел: $PART (ext4, LABEL=cat_OS-Persist)"
echo
echo "Теперь при загрузке выбирай в GRUB:"
echo "  cat_OS Live 64-bit (persistent USB)"
echo
echo "Изменения (Wi-Fi, пакеты, файлы) будут сохраняться на флешке."
