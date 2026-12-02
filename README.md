# cat_OS Live

Свой **live-дистрибутив Linux** (x86_64) с LXQt, fastfetch, терминалом
и поддержкой ext4/NTFS. Собирается в rootless-контейнере, без root.

Ядро — Linux 7.x из Fedora 44. Изменения в live-режиме живут в RAM и
исчезают после перезагрузки. Установщик появится позже.

> Отдельно в `~/os` лежит учебное ядро MyOS с нуля (Multiboot, GDT/IDT,
> прерывания). Это два независимых проекта: здесь — практичный
> дистрибутив, там — эксперимент, как ОС устроена внутри.

## Что внутри

- 64-битное ядро Linux, загрузка BIOS + EFI через GRUB
- **LXQt** (X11, Openbox): панель, меню, окна, файловый менеджер
- **QTerminal** и обычные Linux-команды (`bash`, coreutils, `grep`,
  `sed`, `awk`, `htop`, `tmux`, `curl`, `wget2`, `nano`, `vim`…)
- **Firefox**, **Midori** (Astian AppImage, Gecko), **Netsurf** — браузеры
- **fastfetch** — запускается при открытии терминала, есть в меню
  и на `Ctrl+Alt+F`
- **ext4**: ядро + `e2fsprogs` (`lsblk`, `mkfs.ext4`, `mount`)
- **NTFS**: `ntfs3` в ядре + `ntfs-3g`/`ntfsprogs`
- FAT/exFAT, XFS, Btrfs, `parted`, `gdisk`, `udisks2` (авто-монтирование)
- **DNF 5** — родной пакетный менеджер Fedora 44 (APT не используется: база rpm)
- **Flatpak + Flathub** — system-remote, портал `xdg-desktop-portal-lxqt`
- **dnfdragora** — графический менеджер пакетов
- **snapd** — Snap-пакеты; **Happ** — прокси/VPN на Xray (TUN)
- LightDM с автологином, NetworkManager, chrony, UTF-8, раскладка `us,ru`
  (переключение Alt+Shift)
- **Live-режим**: squashfs + overlayfs, запись в RAM

Пользователь: `live`, пароль: `live`, `sudo` без пароля.

> ISO с Firefox + Midori + Netsurf + Happ/snapd — около **1.9 ГБ**.
> Midori — современный Gecko-браузер от Astian (AppImage, распакован
> в `/opt/midori`), а не старый лёгкий WebKit-Midori. На 1 ГБ RAM оба
> браузера тяжёлые: для быстрого серфинга лучше Netsurf.

## Горячие клавиши

- `Ctrl+Alt+T` — терминал (QTerminal)
- `Ctrl+Alt+E` — файловый менеджер (PCManFM-Qt)
- `Ctrl+Alt+F` — fastfetch в терминале

Эти же приложения есть в меню LXQt.

## Требования

- Linux с `podman` (rootless)
- ~10 ГБ свободного места
- Интернет для скачивания пакетов Fedora
- Для теста: VirtualBox или QEMU

## Сборка

```bash
cd ~/myos-live
./build.sh
```

Результат: `out/cat_OS-live.iso` (+ `.sha256`).

Сборка идёт в контейнере `fedora:44`, root не нужен. Лог: `out/build.log`.
Чтобы сохранить промежуточные файлы (rootfs, squashfs), запусти
`KEEP_BUILD=1 ./build.sh`.

## Запуск

### VirtualBox

```bash
./test-vbox.sh
```

Или вручную: создай VM, включи EFI/BIOS, подключи `out/cat_OS-live.iso`
как DVD и загрузись.

### QEMU

```bash
sudo dnf install -y qemu-system-x86
qemu-system-x86_64 -m 2048 -smp 2 -cdrom out/cat_OS-live.iso
```

### Флешка

```bash
lsblk                                  # найти устройство, например /dev/sdb
sudo dd if=out/cat_OS-live.iso of=/dev/sdb bs=4M status=progress oflag=sync
```

> Осторожно: `dd` затирает всё на выбранном устройстве.

## Проверка внутри системы

```bash
fastfetch                 # сводка
lsblk                     # диски
sudo blkid                # файловые системы
sudo mount /dev/sdb1 /mnt # ext4/NTFS вручную
pcmanfm-qt                # файловый менеджер
```

NTFS монтируется через `ntfs-3g` (или ядерный `ntfs3`), ext4 — нативно.

## Persistence на флешке (без установки)

Live-режим можно сделать сохраняемым, не устанавливая систему на диск.

1. Запиши новый ISO на флешку (`./write-usb.sh /dev/sdb`).
2. Создай раздел persistence:

```bash
cd ~/myos-live
sudo ./setup-persistence.sh /dev/sdb
```

Скрипт:
- проверяет, что это USB и не системный диск
- создаёт в свободном месте раздел `cat_OS-Persist` (ext4)
- делает каталоги `overlay/` и `ovlwork/`
- ничего не устанавливает на внутренний диск

3. При загрузке в GRUB выбери:

```
cat_OS Live 64-bit (persistent USB)
```

Теперь Wi-Fi-профили, установленные пакеты и файлы сохраняются на флешке
между перезагрузками. Внутренний HDD не трогается.

### Консольный режим без GUI

В GRUB есть отдельные пункты:

- **cat_OS Live 64-bit (console, no GUI)** — грузится в
  `multi-user.target`: без LightDM/LXQt, сразу текстовый логин.
  Логин `live`, пароль `live`.
- **cat_OS Live 64-bit (console + persistent)** — то же, но с сохранением
  изменений на раздел `cat_OS-Persist`.

Это удобно на слабых машинах (256–512 МБ RAM): GUI не стартует,
а консоль и `nmtui`/`dnf` работают.

> На 256 МБ используй именно **console, no GUI**: в нём `nomodeset`
> и VGA-консоль, поэтому логин `catos login:` появляется прямо на экране.
> GUI на 256 МБ не влезает — это ожидаемо.
>
> Persistent-пункты без раздела `cat_OS-Persist` больше не ждут Enter:
> добавлен `rd.live.overlay.nouserconfirmprompt`, система продолжит
> с временным overlay в RAM.

Параметры загрузки для этого пункта:

```
rd.live.overlay.overlayfs=1
rd.live.overlay=LABEL=cat_OS-Persist:/overlay
```

Если система пишет `Unable to find a persistent overlay`, проверь:

```bash
lsblk -f /dev/sdb | grep cat_OS-Persist
sudo blkid -L cat_OS-Persist
```

> При перезаписи ISO на ту же флешку таблица разделов перезаписывается.
> Раздел persistence придётся создать заново (данные на нём могут
> сохраниться, если восстановить раздел по тому же смещению, но проще
> делать бэкап важного).

## Пакеты и Flatpak

DNF — родной менеджер, репозитории Fedora 44:

```bash
sudo dnf repolist
sudo dnf search cowsay
sudo dnf install -y cowsay
cowsay cat_OS
```

Flatpak + Flathub:

```bash
flatpak remotes
flatpak search firefox
sudo flatpak install -y flathub org.mozilla.firefox
```

Snap (snapd, `/snap` уже создан):

```bash
snap version
sudo snap install telegram-desktop
```

> Snap Store может быть недоступен без VPN. Для этого в ISO есть
> **Happ** — прокси/VPN на Xray. Меню → **Happ**, либо `happ` в терминале.
> Сервис `happd` включён, модуль `tun` загружается автоматически.

GUI: меню → Система → **dnfdragora**.

Почему DNF, а не APT: база — Fedora (rpm). APT рассчитан на Debian/Ubuntu;
прикручивать его сюда — лишний слой без нормальных репозиториев. Если
нужен именно APT — это уже сборка на Debian, отдельный проект.

В live-режиме установленные пакеты и Flatpak-приложения попадают в
overlay (RAM) и исчезают после перезагрузки. Размер overlay ограничен
ОЗУ. Для постоянной установки нужен persistent-раздел — следующий этап.

## Старые нетбуки (Lenovo S10-3c, Atom N455)

- Atom N455 поддерживает **Intel 64**, но у редких ранних платформ
  64-битный режим мог быть урезан — окончательно проверяется загрузкой.
  Если ядро пишет `requires an x86-64 CPU` — нужна 32-битная сборка
  на другой базе (Debian/Alpine).
- 1 ГБ RAM: LXQt + **zram** (сжатый swap в RAM). В S10-3c один слот
  SO-DIMM, максимум **2 ГБ** — апгрейд настоятельно рекомендуется.
- **GMA 3150**: драйвер `intel` с UXA, включается только для `i915`
  (в VirtualBox/QEMU не мешает).
- **Wi-Fi**: Broadcom BCM4313 (`brcmsmac`) или Atheros AR9285 (`ath9k`),
  firmware уже в ISO. Для NetworkManager обязателен пакет
  **`NetworkManager-wifi`** (в новых сборках включён), настройка —
  `nmtui` или апплет в трее.
- **Звук**: Realtek ALC272 + PipeWire + `pavucontrol-qt`.
- **Питание**: TLP.
- В GRUB есть пункт **«safe graphics / nomodeset»** на случай проблем
  с экраном.
- **`lowram`** — команда для экономии ОЗУ (см. ниже).

## lowram — экономия ОЗУ

```bash
lowram status      # RAM, zram, топ процессов, активные сервисы
sudo lowram on     # применить экономичный профиль
sudo lowram off    # вернуть sysctl/journald к дефолтам
sudo lowram clean  # сбросить page cache (временный эффект)
```

`lowram on`:
- ставит `vm.swappiness=100`, `vm.vfs_cache_pressure=200`,
  уменьшает dirty-ratio (пишет это в `/etc/sysctl.d/99-lowram.conf`)
- ограничивает journald 16 МиБ
- останавливает необязательные сервисы (`dnf*-makecache.timer`,
  `packagekit`, `avahi`, `cups`, `bluetooth`, `ModemManager`), если они есть
- показывает `free -h` до и после

Он **не убивает приложения** и не творит чудес: LXQt в простое всё равно
занимает ~250 МБ. Максимальная экономия — консольный пункт GRUB
`console, no GUI`, а не `lowram`.
- Загрузка: **F12** → USB; в BIOS включить USB Boot / Legacy Boot.
- Изменения в live-режиме не сохраняются — для нетбука позже сделаем
  persistent-раздел.

## Проверено (VirtualBox, BIOS, 1024 МБ RAM)

- загрузка до `graphical.target`, LightDM автологин `live`
- LXQt: панель, обои cat_OS, меню, окна
- `Ctrl+Alt+T` открывает QTerminal, fastfetch запускается сам
- `uname -a` → `Linux myos 7.3.6-200.fc44.x86_64 ... x86_64 GNU/Linux`
- `lsblk -f` → squashfs, ext4 в `/run/rootfsbase`, iso9660 `cat_OS`
- `mkfs.ext4`, `ntfs-3g`, `ntfsfix`, модуль `ntfs3` на месте
- `zramctl` → `/dev/zram0`, 472 МБ, zstd — сжатый swap работает
- `flatpak remotes` → `flathub` (system) + `fedora`
- `sudo dnf -y install cowsay` → пакет скачан из Fedora, GPG-ключ
  импортирован, `cowsay cat_OS` работает
- `wpctl status` → PipeWire/WirePlumber запущены
- `dnfdragora` → `/usr/bin/dnfdragora` (GUI-менеджер пакетов)
- `NetworkManager-wifi` → `libnm-device-plugin-wifi.so`, `nmtui` на месте
- `snap version` / `snap install hello-world` — Snap работает,
  `snapd` и `happd` active
- Happ 4.5.4 запускается (окно Insert Subscription)
- 256 МБ: пункт `console, no GUI` доходит до `catos login:`
  (VGA + `nomodeset`), GUI на 256 МБ не поднимается

## Известные ограничения

- Панель quicklaunch может показывать подсказку
  «Drop application icons here» — используй меню или горячие клавиши
- Нет установщика и аудио-микшера «из коробки» (браузеры уже включены)
- GUI на 256 МБ RAM не работает — только консольный пункт GRUB
- Snap Store/Telegram могут требовать VPN — используй Happ
- `pactl` не установлен (используй `wpctl` или
  `sudo dnf install pulseaudio-utils`)
- Secure Boot не настроен
- Live-режим: изменения не сохраняются после перезагрузки

## Структура

```
myos-live/
├── build.sh                 # полная сборка в podman (rootless)
├── fetch-vendor.sh          # проверка сторонних бинарников в vendor/
├── build-in-container.sh    # пакеты, rootfs, initramfs, squashfs, ISO
├── resume.sh                # досборка ISO из готового rootfs (быстро)
├── resume-in-container.sh   # squashfs + ISO без переустановки пакетов
├── pkgmgr.sh                # доустановка DNF/Flatpak в готовый rootfs
├── pkgmgr-in-container.sh   # пакеты + Flathub remote
├── wifi-fix.sh              # NetworkManager-wifi + nmtui в готовый rootfs
├── setup-persistence.sh     # раздел cat_OS-Persist на USB
├── write-usb.sh             # безопасная запись ISO на USB
├── test-vbox.sh             # тест ISO в VirtualBox (BIOS + скриншот)
├── clean.sh                 # удалить rootfs/ и build/
├── config/                  # os-release, GRUB, LightDM, обои, хоткеи…
└── out/                     # cat_OS-live.iso, .sha256, логи
```

## Исходники и GitHub

В репозитории лежат только скрипты и `config/`. Сборка, образы
и сторонние бинарники не коммитятся:

- `out/`, `build/`, `rootfs/` — результаты сборки (гигабайты);
- `vendor/` — Midori AppImage (133 МБ) и Happ RPM (109 МБ);
  оба больше лимита GitHub в 100 МБ на файл.

Перед сборкой положи их в `vendor/` и проверь:

```bash
./fetch-vendor.sh
```

Ссылки на загрузку: Midori — <https://astian.org/midori-browser/>,
Happ — <https://happ.su/>. Готовый ISO публикуется отдельно
(Release или архив), в git его нет.
