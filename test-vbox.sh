#!/usr/bin/env bash
#
# test-vbox.sh — быстрый тест ISO в VirtualBox (BIOS + COM1-лог + скриншот).
#
set -euo pipefail
cd "$(dirname "$0")"

ISO="$PWD/out/cat_OS-live.iso"
VM="cat_OS-Live-Test"
LOG="/tmp/opencode/myos-live-serial.log"
SHOT="/tmp/opencode/myos-live-screen.png"
WAIT="${WAIT:-90}"

[ -f "$ISO" ] || { echo "Нет $ISO — сначала ./build.sh"; exit 1; }
mkdir -p /tmp/opencode

VBoxManage controlvm "$VM" poweroff >/dev/null 2>&1 || true
VBoxManage unregistervm "$VM" --delete >/dev/null 2>&1 || true
rm -f "$LOG" "$SHOT"

VBoxManage createvm --name "$VM" --ostype Fedora_64 --register >/dev/null
VBoxManage modifyvm "$VM" \
    --memory 1024 --cpus 2 --firmware bios \
    --nic1 nat --audio none --usb off --vram 64 \
    --graphicscontroller vmsvga \
    --boot1 dvd --boot2 disk --boot3 none --boot4 none \
    --uart1 0x3F8 4 --uartmode1 file "$LOG" >/dev/null
VBoxManage storagectl "$VM" --name SATA --add sata --controller IntelAhci >/dev/null
VBoxManage storageattach "$VM" --storagectl SATA --port 1 --device 0 \
    --type dvddrive --medium "$ISO" >/dev/null
VBoxManage storagectl "$VM" --name IDE --add ide >/dev/null 2>&1 || true
VBoxManage storageattach "$VM" --storagectl IDE --port 0 --device 0 \
    --type hdd --medium none >/dev/null 2>&1 || true

echo "==> Запуск VM ($VM), ждём ${WAIT}s..."
VBoxManage startvm "$VM" --type headless >/dev/null

sleep "$WAIT"
VBoxManage controlvm "$VM" screenshotpng "$SHOT" >/dev/null 2>&1 || true
echo "==> Скриншот: $SHOT"
echo "==> Последние строки COM1:"
tail -30 "$LOG" 2>/dev/null || true

# VM остаётся запущенной, чтобы можно было посмотреть глазами:
#   VBoxManage startvm cat_OS-Live-Test   (если headless — открой GUI)
# Остановить: VBoxManage controlvm cat_OS-Live-Test poweroff
