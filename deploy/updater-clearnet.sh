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

version_gt() {
    awk -v a="$1" -v b="$2" 'BEGIN{n=split(a,x,".");m=split(b,y,".");for(i=1;i<=n||i<=m;i++){xi=(i<=n?x[i]:0)+0;yi=(i<=m?y[i]:0)+0;if(xi>yi)exit 0;if(xi<yi)exit 1}exit 1}'
}
asset_url() {
    grep -o "\"browser_download_url\": \"[^\"]*/$1\"" | head -1 | cut -d'"' -f4
}

API="https://api.github.com/repos/$REPO/releases/latest"
release_json=$(fetch "$API" 2>/dev/null || true)
[ -n "$release_json" ] || exit 0
latest=$(printf '%s' "$release_json" | grep -o '"tag_name": "[^"]*"' | head -1 | cut -d'"' -f4 || true)
[ -n "$latest" ] || exit 0
cur=$(cat "$VERSION_FILE" 2>/dev/null || echo none)
[ "$latest" = "$cur" ] && [ "${BELKA_FORCE_UPDATE:-0}" != 1 ] && exit 0
if [ "$cur" != "none" ] && [ "$latest" != "$cur" ]; then
    version_gt "${latest#v}" "${cur#v}" || { echo "belka-updater: refusing downgrade $cur -> $latest" >&2; exit 1; }
fi

LOCK_DIR=/run/belka-updater.lock
mkdir -p /run 2>/dev/null || true
if ! mkdir "$LOCK_DIR" 2>/dev/null; then
    echo "belka-updater: already running"
    exit 0
fi
work=$(mktemp -d)
trap 'rm -rf "$work"; rmdir "$LOCK_DIR" 2>/dev/null || true' EXIT
url=$(printf '%s' "$release_json" | asset_url "$ASSET")
manifest_url=$(printf '%s' "$release_json" | asset_url "release-manifest.json")
sig_url=$(printf '%s' "$release_json" | asset_url "release-manifest.sig")
[ -n "$url" ] && [ -n "$manifest_url" ] && [ -n "$sig_url" ] || { echo "belka-updater: release has no signed manifest" >&2; exit 1; }
fetch "$manifest_url" > "$work/release-manifest.json"
fetch "$sig_url" > "$work/release-manifest.sig"
# Проверяем Ed25519-подпись манифеста установленным бинарником ДО распаковки.
if ! /usr/local/lib/belka-clearnet/belka --verify-release "$work/release-manifest.json" "$work/release-manifest.sig"; then
    echo "belka-updater: manifest signature verification failed" >&2
    exit 1
fi
m_asset=$(grep -o '"asset":"[^"]*"' "$work/release-manifest.json" | cut -d'"' -f4)
m_ver=$(grep -o '"version":"[^"]*"' "$work/release-manifest.json" | cut -d'"' -f4)
m_sha=$(grep -o '"sha256":"[^"]*"' "$work/release-manifest.json" | cut -d'"' -f4)
m_size=$(grep -o '"size":[0-9]*' "$work/release-manifest.json" | cut -d: -f2)
[ "$m_asset" = "$ASSET" ] && [ "v$m_ver" = "$latest" ] || { echo "belka-updater: manifest does not match release/asset" >&2; exit 1; }
case "$m_size" in ''|*[!0-9]*) echo "belka-updater: invalid package size" >&2; exit 1 ;; esac
(ulimit -f "$(( (m_size + 511) / 512 ))"; fetch "$url") > "$work/$ASSET"
got_sha=$(sha256sum "$work/$ASSET" | awk '{print $1}')
got_size=$(wc -c < "$work/$ASSET" | tr -d ' ')
[ "$got_sha" = "$m_sha" ] && [ "$got_size" = "$m_size" ] || { echo "belka-updater: package hash/size mismatch" >&2; exit 1; }
tar -xzf "$work/$ASSET" -C "$work"
staged="$work/belka-clearnet-ubuntu24-x86_64"
[ -f "$staged/install.sh" ] || { echo "belka-updater: no install.sh in the tarball" >&2; exit 1; }
pkg_ver=$(cat "$staged/version.txt" 2>/dev/null || true)
[ "v$pkg_ver" = "$latest" ] || { echo "belka-updater: package version '$pkg_ver' does not match release '$latest'" >&2; exit 1; }
[ -s "$staged/belka" ] || { echo "belka-updater: package has no belka binary" >&2; exit 1; }

domain=$(cat "$DOMAIN_FILE" 2>/dev/null || echo "")
if [ -n "$domain" ]; then
    BELKA_DEFER_VERSION=1 sh "$staged/install.sh" "$domain"
else
    BELKA_DEFER_VERSION=1 BELKA_MODE=ip sh "$staged/install.sh"
fi
install -d -m 755 "$DATA_DIR/updates"
if [ -f "$staged/belka.apk" ]; then
    install -m 644 "$staged/belka.apk" "$DATA_DIR/updates/belka.apk"
    [ -f "$staged/android-latest.json" ] && install -m 644 "$staged/android-latest.json" "$DATA_DIR/updates/android-latest.json"
fi
systemctl restart belka-clearnet.service
ready=0
for attempt in 1 2 3 4 5 6 7 8 9 10; do
    if systemctl is-active --quiet belka-clearnet.service &&
       curl -fsS --max-time 2 http://127.0.0.1:18743/stats >/dev/null; then
        ready=1
        break
    fi
    sleep 1
done
[ "$ready" = 1 ] || { echo "belka-updater: new service did not become ready" >&2; exit 1; }
printf '%s' "$latest" > "$VERSION_FILE.tmp"
mv -f "$VERSION_FILE.tmp" "$VERSION_FILE"
echo "Belka updated to $latest"
