#!/usr/bin/env bash
# Проверяет наличие сторонних бинарников, которые НЕ лежат в git.
# Скачиваются вручную в vendor/ (эти файлы больше лимита GitHub).
set -u

cd "$(dirname "$0")"
VENDOR="vendor"
mkdir -p "$VENDOR"

midori="$VENDOR/Midori.AppImage"
happ="$VENDOR/Happ.linux.x64.rpm"
missing=0

check() {
    local path="$1" url="$2" note="$3"
    if [ -f "$path" ]; then
        echo "[ok]   $path  ($(du -h "$path" | cut -f1))"
    else
        echo "[нет]  $path"
        echo "       $note"
        echo "       $url"
        missing=1
    fi
}

check "$midori" "https://astian.org/midori-browser/" \
    "Midori Browser (Astian) — AppImage x86_64, положить как vendor/Midori.AppImage"
check "$happ" "https://happ.su/" \
    "Happ — Linux x64 RPM, положить как vendor/Happ.linux.x64.rpm"

if [ "$missing" -eq 1 ]; then
    echo
    echo "Положи файлы в vendor/ и повтори сборку."
    exit 1
fi

echo "Всё на месте."
