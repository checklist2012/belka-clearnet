#!/bin/sh
set -eu

if [ "$#" -ne 1 ]; then
    echo "Использование: sudo sh install.sh chat.example.org" >&2
    exit 2
fi
domain=$1
case "$domain" in
    *[!a-z0-9.-]*) echo 'Недопустимый символ в DNS-имени.' >&2; exit 2 ;;
esac
test "${#domain}" -le 253
if ! printf '%s\n' "$domain" | grep -Eq '^([a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z]([a-z0-9-]{0,61}[a-z0-9])?$'; then
    echo 'Укажите DNS-имя без схемы и порта, в нижнем регистре.' >&2
    exit 2
fi
if [ "$(id -u)" -ne 0 ] || [ "$(uname -m)" != x86_64 ]; then
    echo 'Установщик запускается от root на Ubuntu x86-64.' >&2
    exit 1
fi
if ! getent ahostsv4 "$domain" >/dev/null; then
    echo "У $domain пока нет доступной DNS-записи A. Создайте её для публичного IPv4 VPS." >&2
    exit 1
fi

here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
test -r "$here/belka"
test -r "$here/belka-clearnet.service"
if ! command -v caddy >/dev/null || ! command -v openssl >/dev/null; then
    apt-get update
    apt-get install -y --no-install-recommends caddy openssl ca-certificates
fi

config=/etc/caddy/Caddyfile
site=/etc/caddy/belka-clearnet.caddy
import="import $site"
test -f "$config"
stage=$(mktemp -d /etc/caddy/.belka-install.XXXXXX)
trap 'rm -f "$stage/site" "$stage/check" "$stage/Caddyfile"; rmdir "$stage"' EXIT

cat > "$stage/site" <<EOF
http://$domain {
    redir https://$domain{uri} permanent
}

https://$domain {
    reverse_proxy 127.0.0.1:18743
}
EOF
# Keep relative imports rooted beside the original Caddyfile during validation.
check=$(mktemp /etc/caddy/.belka-check.XXXXXX)
trap 'rm -f "$check" "$stage/site"; rmdir "$stage"' EXIT
awk -v existing="$import" -v staged="import $stage/site" '
    $0 == existing { print staged; found = 1; next }
    { print }
    END { if (!found) { print ""; print staged } }
' "$config" > "$check"
caddy validate --config "$check" --adapter caddyfile

install -d -m 755 /usr/local/lib/belka-clearnet
install -d -m 700 /etc/belka-clearnet
envfile=/etc/belka-clearnet/env
if [ ! -e "$envfile" ]; then
    umask 077
    code=$(openssl rand -hex 24)
    printf 'BELKA_BOOTSTRAP_CODE=%s\n' "$code" > "$envfile"
fi
install -m 755 "$here/belka" /usr/local/lib/belka-clearnet/.belka-install
mv -f /usr/local/lib/belka-clearnet/.belka-install /usr/local/lib/belka-clearnet/belka
install -m 644 "$here/belka-clearnet.service" /etc/systemd/system/belka-clearnet.service
install -m 644 "$stage/site" "$site"
if ! grep -Fxq "$import" "$config"; then
    # Append only our import; preserve the rest of the site's configuration.
    printf '\n%s\n' "$import" >> "$config"
fi

systemctl daemon-reload
systemctl enable belka-clearnet.service caddy.service
systemctl restart belka-clearnet.service
systemctl reload-or-restart caddy.service

printf 'Belka Clearnet: https://%s/\n' "$domain"
printf 'Код первого администратора: sudo cat %s\n' "$envfile"
