#!/bin/sh
# Автообновление Belka Clearnet: раз в сутки проверяет последний релиз
# на GitHub, при новой версии скачивает тарбол и ставит его тем же
# установщиком, что и ручная установка. Отключается настройкой
# «Автообновление сервера с GitHub» в админке Belka (файл auto-update
# в каталоге данных = 0) или BELKA_AUTOUPDATE=0 в окружении сервиса.
#
# Для приватного репозитория релизов нужен токен: положи fine-grained PAT
# (доступ только к этому репозиторию, Contents: Read-only) в
# /etc/belka-clearnet/github-token (chmod 600). Для публичного репозитория
# токен не нужен; для приватного — обязателен.
set -eu

DATA_DIR="${BELKA_DATA_DIR:-/var/lib/belka-clearnet}"
REPO="${BELKA_REPO:-checklist2012/belka-clearnet}"
VERSION_FILE=/etc/belka-clearnet/version
DOMAIN_FILE=/etc/belka-clearnet/domain
TOKEN_FILE=/etc/belka-clearnet/github-token
ASSET=belka-clearnet-x86_64.tar.gz

if [ "${BELKA_AUTOUPDATE:-1}" = 0 ]; then exit 0; fi
if [ "$(cat "$DATA_DIR/auto-update" 2>/dev/null || echo 1)" = 0 ]; then exit 0; fi

fetch() {
    if command -v curl >/dev/null 2>&1; then
        if [ -r "$TOKEN_FILE" ]; then
            # Токен передаём curl через конфиг со stdin, а не аргументом:
            # иначе он виден в /proc/<pid>/cmdline и ps.
            printf 'header = "Authorization: Bearer %s"\n' "$(cat "$TOKEN_FILE" | tr -d '\r\n')" | curl -fsSL -K - "$1"
        else
            curl -fsSL "$1"
        fi
    else
        wget -qO- "$1"
    fi
}

API="https://api.github.com/repos/$REPO/releases/latest"
latest=$(fetch "$API" 2>/dev/null | grep -o '"tag_name": "[^"]*"' | head -1 | cut -d'"' -f4 || true)
[ -n "$latest" ] || exit 0
cur=$(cat "$VERSION_FILE" 2>/dev/null || echo none)
[ "$latest" = "$cur" ] && [ "${BELKA_FORCE_UPDATE:-0}" != 1 ] && exit 0

LOCK_DIR=/run/belka-updater.lock
mkdir -p /run 2>/dev/null || true
if ! mkdir "$LOCK_DIR" 2>/dev/null; then
    echo "belka-updater: already running"
    exit 0
fi
work=$(mktemp -d)
trap 'rm -rf "$work"; rmdir "$LOCK_DIR" 2>/dev/null || true' EXIT
url=$(fetch "$API" 2>/dev/null | grep -o "\"browser_download_url\": \"[^\"]*$ASSET\"" | head -1 | cut -d'"' -f4 || true)
[ -n "$url" ] || exit 0
fetch "$url" > "$work/$ASSET"
tar -xzf "$work/$ASSET" -C "$work"
staged="$work/belka-clearnet-ubuntu24-x86_64"
[ -f "$staged/install.sh" ] || { echo "belka-updater: no install.sh in the tarball" >&2; exit 1; }
pkg_ver=$(cat "$staged/version.txt" 2>/dev/null || true)
[ "v$pkg_ver" = "$latest" ] || { echo "belka-updater: package version '$pkg_ver' does not match release '$latest'" >&2; exit 1; }
[ -s "$staged/belka" ] || { echo "belka-updater: package has no belka binary" >&2; exit 1; }

domain=$(cat "$DOMAIN_FILE" 2>/dev/null || echo "")
if [ -n "$domain" ]; then
    sh "$staged/install.sh" "$domain"
else
    BELKA_MODE=ip sh "$staged/install.sh"
fi
install -d -m 755 "$DATA_DIR/updates"
if [ -f "$staged/belka.apk" ]; then
    install -m 644 "$staged/belka.apk" "$DATA_DIR/updates/belka.apk"
    [ -f "$staged/android-latest.json" ] && install -m 644 "$staged/android-latest.json" "$DATA_DIR/updates/android-latest.json"
fi
printf '%s' "$latest" > "$VERSION_FILE.tmp" && mv "$VERSION_FILE.tmp" "$VERSION_FILE"
systemctl restart belka-clearnet.service || true
echo "Belka updated to $latest"
