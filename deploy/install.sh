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
[ "$ROOT_CHECK" = 0 ] || { echo "Run as root: sudo sh install.sh ..." >&2; exit 1; }
[ "$(uname -m)" = x86_64 ] || { echo "This installer targets x86_64 VPS, you have: $(uname -m)" >&2; exit 1; }

here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
test -r "$here/belka" || { echo "The package has no belka binary — corrupted archive?" >&2; exit 1; }
test -r "$here/belka-clearnet.service" || { echo "The package has no belka-clearnet.service — corrupted archive?" >&2; exit 1; }

MODE="${BELKA_MODE:-auto}"
case "$MODE" in auto|domain|ip) ;; *) echo "BELKA_MODE must be auto, domain or ip (you set: $MODE)" >&2; exit 2 ;; esac

DOMAIN="${1:-${BELKA_DOMAIN:-}}"
case "$DOMAIN" in
    ''|*[!a-z0-9.-]*) DOMAIN="" ;;
esac
if [ -n "$DOMAIN" ] && ! printf '%s\n' "$DOMAIN" | grep -Eq '^([a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z]([a-z0-9-]{0,61}[a-z0-9])?$'; then
    echo "Domain '$DOMAIN' does not look like a DNS name — ignoring it and auto-detecting instead."
    DOMAIN=""
fi

# Interactive menu (Zapret-Manager style) when a terminal is present.
# Choices: 1) domain + Caddy (443)  2) IP + self-signed tlswrap (8443)
#          3) force tlswrap on 8443 even if a domain was detected  0) auto
# Skipped automatically when there is no terminal (updater / pipes).
if [ -z "${BELKA_MODE:-}" ] && [ "${BELKA_MENU:-1}" != 0 ] && { [ -t 0 ] || [ -e /dev/tty ]; }; then
    {
        printf '\n\033[1;36m  BELKA INSTALLER\033[0m\n'
        printf '  Pick the HTTPS mode:\n\n'
        printf '  \033[1;33m1)\033[0m Domain + Caddy — free Let'\''s Encrypt certificate on 443\n'
        printf '  \033[1;33m2)\033[0m IP only — self-signed certificate on 8443 (tlswrap)\n'
        printf '  \033[1;33m3)\033[0m IP only — force tlswrap on 8443 even if a domain is detected\n'
        printf '  \033[1;33m0)\033[0m Auto — decide for me (default)\n\n'
        printf '  Choice [0]: '
    } >/dev/tty 2>/dev/null || true
    choice=""
    read -r choice </dev/tty 2>/dev/null || choice=""
    case "$choice" in
        1)
            MODE=domain
            if [ -z "$DOMAIN" ]; then
                printf '  Domain (e.g. chat.example.org): ' >/dev/tty 2>/dev/null || true
                read -r DOMAIN </dev/tty 2>/dev/null || DOMAIN=""
            fi
            ;;
        2|3) MODE=ip ;;
    esac
fi

# Домен без вопросов: FQDN хоста → обратный DNS основного IP.
if [ -z "$DOMAIN" ]; then
    hn=$(hostname -f 2>/dev/null || true)
    case "$hn" in *.*) DOMAIN=$hn ;; esac
fi
if [ -z "$DOMAIN" ]; then
    ip0=$(hostname -I 2>/dev/null | awk '{print $1}')
    if [ -n "$ip0" ]; then
        rd=$(getent hosts "$ip0" 2>/dev/null | awk '{print $2}' | head -1 || true)
        case "$rd" in *.*) DOMAIN=$rd ;; esac
    fi
fi

# --- Пакеты: ставим всё недостающее сами -------------------------------------
export DEBIAN_FRONTEND=noninteractive
pkgs=""
command -v curl >/dev/null 2>&1 || pkgs="$pkgs curl"
command -v openssl >/dev/null 2>&1 || pkgs="$pkgs openssl"
command -v tar >/dev/null 2>&1 || pkgs="$pkgs tar"
apt-get update
if [ -n "$pkgs" ]; then
    echo "==> installing packages:$pkgs"
    # shellcheck disable=SC2086
    apt-get install -y --no-install-recommends $pkgs ca-certificates
fi
# --- Режим --------------------------------------------------------------------
want_domain=0
if [ "$MODE" = domain ]; then want_domain=1; fi
if [ "$MODE" = auto ] && [ -n "$DOMAIN" ] && getent ahostsv4 "$DOMAIN" >/dev/null 2>&1; then
    want_domain=1
fi
if [ "$MODE" = domain ] && [ -z "$DOMAIN" ]; then
    echo "WARNING: BELKA_MODE=domain needs a domain — falling back to IP mode."
    want_domain=0
fi
if [ "$want_domain" = 1 ] && [ -n "$DOMAIN" ] && ! getent ahostsv4 "$DOMAIN" >/dev/null 2>&1; then
    echo "WARNING: domain $DOMAIN has no A record pointing at this VPS yet."
    echo "Installing Belka in IP mode (tlswrap :8443); when DNS is ready,"
    echo "re-run the installer with the domain — it will add Caddy and HTTPS on 443."
    want_domain=0
fi
if [ "$want_domain" = 1 ] && ! command -v caddy >/dev/null 2>&1; then
    echo "==> installing Caddy for domain mode"
    apt-get install -y --no-install-recommends caddy || true
fi
if [ "$want_domain" = 1 ] && ! command -v caddy >/dev/null 2>&1; then
    echo "WARNING: could not install Caddy — falling back to IP mode (tlswrap :8443)."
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
    echo "==> first-administrator code generated and written to $envfile"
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
# APK для самообновления Android (/updates/android). Старый файл удаляем
# всегда, даже если пакет пришёл без APK, иначе сервер спамит обновлением.
data_dir="${BELKA_DATA_DIR:-/var/lib/belka-clearnet}"
update_dir="$data_dir/updates"
rm -f "$update_dir/belka.apk" "$update_dir/android-latest.json" 2>/dev/null || true
if [ -f "$here/belka.apk" ]; then
    mkdir -p "$update_dir"
    install -m 644 "$here/belka.apk" "$update_dir/belka.apk"
    [ -f "$here/android-latest.json" ] && install -m 644 "$here/android-latest.json" "$update_dir/android-latest.json"
fi

if [ -f "$here/version.txt" ]; then
	ver=$(cat "$here/version.txt")
	ver=${ver#v}
else
	ver=$(grep -o '"versionName"[[:space:]]*:[[:space:]]*"[^"]*"' "$here/android-latest.json" 2>/dev/null | head -1 | cut -d'"' -f4 || true)
fi
if [ -n "$ver" ]; then
	mkdir -p "$(dirname /etc/belka-clearnet/version)"
	printf 'v%s' "$ver" > /etc/belka-clearnet/version
fi
[ -n "$DOMAIN" ] && printf '%s' "$DOMAIN" > /etc/belka-clearnet/domain || true

# --- Ветка HTTPS ---------------------------------------------------------------
if [ "$want_domain" = 1 ]; then
    echo "==> mode: domain $DOMAIN (Caddy, HTTPS 443, Let's Encrypt certificate)"
    config=/etc/caddy/Caddyfile
    site=/etc/caddy/belka-clearnet.caddy
    import="import $site"
    test -f "$config" || { echo "No $config — Caddy is not fully installed. Falling back to IP mode." >&2; want_domain=0; }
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
    # Один trap на все временные файлы (второй перезаписал бы первый).
    trap 'rm -f "$check" "$stage/site" "$stage/check" "$stage/Caddyfile"; rmdir "$stage"' EXIT
    awk -v existing="$import" -v staged="import $stage/site" '
        $0 == existing { print staged; found = 1; next }
        { print }
        END { if (!found) { print ""; print staged } }
    ' "$config" > "$check"
    if ! caddy validate --config "$check" --adapter caddyfile; then
        echo "Caddy config invalid — falling back to IP mode." >&2
        want_domain=0
    else
        install -m 644 "$stage/site" "$site"
        if ! grep -Fxq "$import" "$config"; then
            printf '\n%s\n' "$import" >> "$config"
        fi
        systemctl enable caddy.service >/dev/null 2>&1 || true
        systemctl reload-or-restart caddy.service
        printf '\nBelka is ready: https://%s/\n' "$DOMAIN"
    fi
fi

if [ "$want_domain" = 0 ]; then
    echo "==> mode: IP (tlswrap, HTTPS :8443, certificate generated by the installer)"
    test -r "$here/tlswrap" || { echo "The package has no tlswrap binary — IP mode needs a package with tlswrap (fresh release)." >&2; exit 1; }
    test -r "$here/belka-clearnet-tlswrap.service" || { echo "The package has no belka-clearnet-tlswrap.service — corrupted archive?" >&2; exit 1; }

    tls_dir=/etc/belka-clearnet/tls
    hosts="localhost,127.0.0.1"
    [ -n "$PUBIP" ] && hosts="$hosts,$PUBIP"
    [ -n "$DOMAIN" ] && hosts="$hosts,$DOMAIN"
    hn=$(hostname -f 2>/dev/null || true)
    [ -n "$hn" ] && hosts="$hosts,$hn"
    if [ ! -s "$tls_dir/server.crt" ] || [ "${BELKA_CLEAN_TLS:-0}" = 1 ]; then
        install -d -m 700 "$tls_dir"
        echo "==> issuing certificate for: $hosts"
        "$here/tlswrap" -dir "$tls_dir" -init-hosts "$hosts"
    else
        echo "==> certificate already exists in $tls_dir (re-issue: BELKA_CLEAN_TLS=1)"
    fi
    install -m 755 "$here/tlswrap" /usr/local/lib/belka-clearnet/.tlswrap-install
    mv -f /usr/local/lib/belka-clearnet/.tlswrap-install /usr/local/lib/belka-clearnet/tlswrap
    install -m 644 "$here/belka-clearnet-tlswrap.service" /etc/systemd/system/belka-clearnet-tlswrap.service
    systemctl daemon-reload
    systemctl enable belka-clearnet-tlswrap.service >/dev/null 2>&1 || true
    systemctl restart belka-clearnet-tlswrap.service

    # Файрвол не блокируем сами себе путь: если ufw включён — открыть 8443.
    if command -v ufw >/dev/null 2>&1 && ufw status 2>/dev/null | grep -q "Status: active"; then
        ufw allow 8443/tcp >/dev/null 2>&1 && echo "==> ufw: port 8443 allowed" || echo "WARNING: ufw is active — open port 8443/tcp manually (ufw allow 8443/tcp)."
    fi

    printf '\nBelka is ready: https://%s:8443/\n' "${PUBIP:-SERVER_IP}"
    printf 'Certificate (CA): %s/ca.crt — copy it to your devices and trust it so the browser padlock turns green instead of the red shield. Optional: Belka works without it too.\n' "$tls_dir"
fi

printf 'First administrator code: sudo cat %s\n' "$envfile"
printf 'Check: systemctl status belka-clearnet --no-pager\n'
