#!/bin/sh
# Установка Belka Clearnet из пакета. Всё делает сам, вопросов не задаёт:
#
#   sudo sh install.sh chat.example.org     # доменный режим (Caddy, HTTPS 443)
#   sudo sh install.sh                      # авто: домен найдём сами, иначе tlswrap :8443
#   sudo BELKA_MODE=ip sh install.sh        # принудительно tlswrap на 8443 с автогенерацией сертификата
#
# Режимы:
#   domain — Caddy + Let's Encrypt на 443 (нужен домен с A-записью на этот VPS);
#   ip     — tlswrap на 8443 с самоподписанным сертификатом, который установщик
#            выпускает сам под IP/домен этого сервера (CA: /etc/belka-clearnet/tls/ca.crt).
# BELKA_MODE=auto (по умолчанию): domain, если домен задан/определился и DNS
# уже смотрит на VPS; иначе ip. Ручных шагов от пользователя не требуется.
set -eu

ROOT_CHECK=$(id -u)
[ "$ROOT_CHECK" = 0 ] || { echo "Установщик запускается от root: sudo sh install.sh ..." >&2; exit 1; }
[ "$(uname -m)" = x86_64 ] || { echo "Установщик рассчитан на x86_64 VPS, у тебя: $(uname -m)" >&2; exit 1; }

here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
test -r "$here/belka" || { echo "В пакете нет бинарника belka — архив повреждён?" >&2; exit 1; }
test -r "$here/belka-clearnet.service" || { echo "В пакете нет belka-clearnet.service — архив повреждён?" >&2; exit 1; }

MODE="${BELKA_MODE:-auto}"
case "$MODE" in auto|domain|ip) ;; *) echo "BELKA_MODE должен быть auto, domain или ip (у тебя: $MODE)" >&2; exit 2 ;; esac

DOMAIN="${1:-${BELKA_DOMAIN:-}}"
case "$DOMAIN" in
    ''|*[!a-z0-9.-]*) DOMAIN="" ;;
esac
if [ -n "$DOMAIN" ] && ! printf '%s\n' "$DOMAIN" | grep -Eq '^([a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z]([a-z0-9-]{0,61}[a-z0-9])?$'; then
    echo "Домен «$DOMAIN» не похож на DNS-имя — игнорирую и пробую определить сам."
    DOMAIN=""
fi
# Домен без вопросов: FQDN хоста → обратный DNS основного IP.
if [ -z "$DOMAIN" ]; then
    hn=$(hostname -f 2>/dev/null || true)
    case "$hn" in *.*.*) DOMAIN=$hn ;; esac
fi
if [ -z "$DOMAIN" ]; then
    ip0=$(hostname -I 2>/dev/null | awk '{print $1}')
    if [ -n "$ip0" ]; then
        rd=$(getent hosts "$ip0" 2>/dev/null | awk '{print $2}' | head -1 || true)
        case "$rd" in *.*.*) DOMAIN=$rd ;; esac
    fi
fi

# --- Пакеты: ставим всё недостающее сами -------------------------------------
export DEBIAN_FRONTEND=noninteractive
pkgs=""
command -v curl >/dev/null 2>&1 || pkgs="$pkgs curl"
command -v openssl >/dev/null 2>&1 || pkgs="$pkgs openssl"
command -v tar >/dev/null 2>&1 || pkgs="$pkgs tar"
if [ -n "$pkgs" ]; then
    echo "==> ставлю пакеты:$pkgs"
    apt-get update
    # shellcheck disable=SC2086
    apt-get install -y --no-install-recommends $pkgs ca-certificates
fi
# --- Режим --------------------------------------------------------------------
want_domain=0
if [ "$MODE" = domain ]; then want_domain=1; fi
if [ "$MODE" = auto ] && [ -n "$DOMAIN" ] && getent ahostsv4 "$DOMAIN" >/dev/null 2>&1; then
    want_domain=1
fi
if [ "$want_domain" = 1 ] && [ -n "$DOMAIN" ] && ! getent ahostsv4 "$DOMAIN" >/dev/null 2>&1; then
    echo "ВНИМАНИЕ: у домена $DOMAIN пока нет DNS-записи A на этот VPS."
    echo "Ставлю Belka в IP-режиме (tlswrap :8443); когда DNS появится,"
    echo "перезапусти установщик с доменом — он добавит Caddy и HTTPS на 443."
    want_domain=0
fi
if [ "$want_domain" = 1 ] && ! command -v caddy >/dev/null 2>&1; then
    echo "==> ставлю Caddy для доменного режима"
    apt-get install -y --no-install-recommends caddy || true
fi
if [ "$want_domain" = 1 ] && ! command -v caddy >/dev/null 2>&1; then
    echo "ВНИМАНИЕ: Caddy поставить не удалось — ставлю Belka в IP-режиме (tlswrap :8443)."
    want_domain=0
fi

PUBIP=$(hostname -I 2>/dev/null | awk '{print $1}')

# --- Общее: бинарь, env с кодом админа, служба Belka --------------------------
install -d -m 755 /usr/local/lib/belka-clearnet
install -d -m 700 /etc/belka-clearnet
envfile=/etc/belka-clearnet/env
if [ ! -e "$envfile" ]; then
    umask 077
    code=$(openssl rand -hex 24)
    printf 'BELKA_BOOTSTRAP_CODE=%s\n' "$code" > "$envfile"
    echo "==> код первого администратора сгенерирован и записан в $envfile"
fi
install -m 755 "$here/belka" /usr/local/lib/belka-clearnet/.belka-install
mv -f /usr/local/lib/belka-clearnet/.belka-install /usr/local/lib/belka-clearnet/belka
install -m 644 "$here/belka-clearnet.service" /etc/systemd/system/belka-clearnet.service

systemctl daemon-reload
systemctl enable belka-clearnet.service >/dev/null 2>&1 || true
systemctl restart belka-clearnet.service

# Автообновление с GitHub: скрипт + systemd timer (ежедневно). Включается и
# выключается настройкой в админке Belka (auto-update в каталоге данных).
if [ -f "$here/updater-clearnet.sh" ]; then
    install -m 755 "$here/updater-clearnet.sh" /usr/local/lib/belka-clearnet/updater.sh
    install -m 644 "$here/belka-updater.service" /etc/systemd/system/belka-updater.service
    install -m 644 "$here/belka-updater.timer" /etc/systemd/system/belka-updater.timer
    systemctl daemon-reload
    systemctl enable --now belka-updater.timer >/dev/null 2>&1 || true
fi
# Маркеры версии/домена для updater-а: версию берём из android-latest.json пакета.
if [ -f "$here/android-latest.json" ]; then
    ver=$(grep -o '"versionName":"[^"]*"' "$here/android-latest.json" | head -1 | cut -d'"' -f4 || true)
    [ -n "$ver" ] && printf 'v%s' "$ver" > /etc/belka-clearnet/version
fi
[ -n "$DOMAIN" ] && printf '%s' "$DOMAIN" > /etc/belka-clearnet/domain || true

# --- Ветка HTTPS ---------------------------------------------------------------
if [ "$want_domain" = 1 ]; then
    echo "==> режим: домен $DOMAIN (Caddy, HTTPS 443, сертификат Let's Encrypt)"
    config=/etc/caddy/Caddyfile
    site=/etc/caddy/belka-clearnet.caddy
    import="import $site"
    test -f "$config" || { echo "Нет $config — Caddy установлен не полностью. Ставлю IP-режим." >&2; want_domain=0; }
fi

if [ "$want_domain" = 1 ]; then
    stage=$(mktemp -d /etc/caddy/.belka-install.XXXXXX)
    trap 'rm -f "$stage/site" "$stage/check" "$stage/Caddyfile"; rmdir "$stage"' EXIT
    cat > "$stage/site" <<EOF
http://$DOMAIN {
    redir https://$DOMAIN{uri} permanent
}

https://$DOMAIN {
    reverse_proxy 127.0.0.1:18743
}
EOF
    check=$(mktemp /etc/caddy/.belka-check.XXXXXX)
    trap 'rm -f "$check" "$stage/site"; rmdir "$stage"' EXIT
    awk -v existing="$import" -v staged="import $stage/site" '
        $0 == existing { print staged; found = 1; next }
        { print }
        END { if (!found) { print ""; print staged } }
    ' "$config" > "$check"
    caddy validate --config "$check" --adapter caddyfile
    install -m 644 "$stage/site" "$site"
    if ! grep -Fxq "$import" "$config"; then
        printf '\n%s\n' "$import" >> "$config"
    fi
    systemctl enable caddy.service >/dev/null 2>&1 || true
    systemctl reload-or-restart caddy.service
    printf '\nBelka готова: https://%s/\n' "$DOMAIN"
else
    echo "==> режим: IP (tlswrap, HTTPS :8443, сертификат выпускает установщик)"
    test -r "$here/tlswrap" || { echo "В пакете нет бинарника tlswrap — IP-режим невозможен, нужен пакет с tlswrap (свежий релиз)." >&2; exit 1; }
    test -r "$here/belka-clearnet-tlswrap.service" || { echo "В пакете нет belka-clearnet-tlswrap.service — архив повреждён?" >&2; exit 1; }

    tls_dir=/etc/belka-clearnet/tls
    hosts="localhost,127.0.0.1"
    [ -n "$PUBIP" ] && hosts="$hosts,$PUBIP"
    [ -n "$DOMAIN" ] && hosts="$hosts,$DOMAIN"
    hn=$(hostname -f 2>/dev/null || true)
    [ -n "$hn" ] && hosts="$hosts,$hn"
    if [ ! -s "$tls_dir/server.crt" ] || [ "${BELKA_CLEAN_TLS:-0}" = 1 ]; then
        install -d -m 700 "$tls_dir"
        echo "==> выпускаю сертификат для: $hosts"
        "$here/tlswrap" -dir "$tls_dir" -init-hosts "$hosts"
    else
        echo "==> сертификат уже есть в $tls_dir (перевыпуск: BELKA_CLEAN_TLS=1)"
    fi
    install -m 755 "$here/tlswrap" /usr/local/lib/belka-clearnet/.tlswrap-install
    mv -f /usr/local/lib/belka-clearnet/.tlswrap-install /usr/local/lib/belka-clearnet/tlswrap
    install -m 644 "$here/belka-clearnet-tlswrap.service" /etc/systemd/system/belka-clearnet-tlswrap.service
    systemctl daemon-reload
    systemctl enable belka-clearnet-tlswrap.service >/dev/null 2>&1 || true
    systemctl restart belka-clearnet-tlswrap.service

    # Файрвол не блокируем сами себе путь: если ufw включён — открыть 8443.
    if command -v ufw >/dev/null 2>&1 && ufw status 2>/dev/null | grep -q "Status: active"; then
        ufw allow 8443/tcp >/dev/null 2>&1 && echo "==> ufw: порт 8443 открыт" || echo "ВНИМАНИЕ: ufw включён — открой порт 8443/tcp вручную (ufw allow 8443/tcp)."
    fi

    printf '\nBelka готова: https://%s:8443/\n' "${PUBIP:-IP_СЕРВЕРА}"
    printf 'Сертификат (CA): %s/ca.crt — скопируй на устройства и доверь ему, иначе браузер будет ругаться на самоподписанный сертификат.\n' "$tls_dir"
fi

printf 'Код первого администратора: sudo cat %s\n' "$envfile"
printf 'Проверка: systemctl status belka-clearnet --no-pager\n'
