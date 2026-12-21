#!/bin/sh
# Belka Clearnet на чистый VPS одной командой:
#
#   curl -fsSL https://raw.githubusercontent.com/<checklist2012>/belka-clearnet/main/install.sh | sh -s -- chat.example.org
#   curl -fsSL https://raw.githubusercontent.com/<checklist2012>/belka-clearnet/main/install.sh | sh
#
# Всё ставит сам и ни о чём не спрашивает. Режимы HTTPS (BELKA_MODE=auto|domain|ip):
#   domain — Caddy + Let's Encrypt на 443 по домену (аргумент, BELKA_DOMAIN или автоопределение);
#   ip     — tlswrap на 8443, сертификат выпускает установщик сам под IP этого VPS.
# Домен можно также задать env: BELKA_DOMAIN=chat.example.org sh install.sh
# Зависимости (curl, ca-certificates, openssl, при нужде caddy) ставит сам через apt.
# Нужен только root на Debian/Ubuntu x86_64.
#
# Настройка без правок файла: BELKA_REPO=owner/belka-clearnet,
# BELKA_RELEASE=v1.2.3 (по умолчанию latest), BELKA_MODE=ip|domain|auto.
set -eu

# Владелец репозитория: замени checklist2012 на свой GitHub-аккаунт при первом запуске.
BELKA_REPO="${BELKA_REPO:-checklist2012/belka-clearnet}"
BELKA_RELEASE="${BELKA_RELEASE:-latest}"
DOMAIN="${1:-${BELKA_DOMAIN:-}}"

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
            BELKA_MODE=domain; export BELKA_MODE
            if [ -z "$DOMAIN" ]; then
                printf '  Domain (e.g. chat.example.org): ' >/dev/tty 2>/dev/null || true
                read -r DOMAIN </dev/tty 2>/dev/null || DOMAIN=""
            fi
            ;;
        2|3) BELKA_MODE=ip; export BELKA_MODE ;;
    esac
fi

PKG=belka-clearnet-x86_64.tar.gz

fail() { echo "Error: $*" >&2; exit 1; }

[ "$(id -u)" = 0 ] || fail "Run as root (sudo sh install.sh ...)."
# Домен без вопросов: FQDN этого хоста → обратный DNS основного IP → только
# если не определился и есть терминал — спросим; без терминала упадём честно.
if [ -z "$DOMAIN" ]; then
	hn=$(hostname -f 2>/dev/null || true)
	case "$hn" in *.*.*) DOMAIN=$hn ;; esac
fi
if [ -z "$DOMAIN" ]; then
	ip=$(hostname -I 2>/dev/null | awk '{print $1}')
	if [ -n "$ip" ]; then
		rd=$(getent hosts "$ip" 2>/dev/null | awk '{print $2}' | head -1 || true)
		case "$rd" in *.*.*) DOMAIN=$rd ;; esac
	fi
fi
if [ -z "$DOMAIN" ] && [ -t 0 ]; then
	printf 'Belka domain (e.g. chat.example.org): '
	read -r DOMAIN
fi
if [ -z "$DOMAIN" ]; then
	echo "Domain not detected — installing in IP mode: HTTPS on :8443 (tlswrap), the installer generates the certificate itself."
fi
case "$(uname -m)" in
	x86_64) ;;
	*) fail "An x86_64 VPS is required, you have: $(uname -m)" ;;
esac
if [ -r /etc/os-release ]; then
	. /etc/os-release
	case "${ID:-} ${ID_LIKE:-}" in
		*debian*|*ubuntu*) ;;
		*) fail "Debian/Ubuntu is required (you have: ${ID:-unknown})." ;;
	esac
fi

export DEBIAN_FRONTEND=noninteractive
command -v curl >/dev/null 2>&1 || { apt-get update && apt-get install -y --no-install-recommends curl ca-certificates; }
command -v openssl >/dev/null 2>&1 || apt-get install -y --no-install-recommends openssl || true
command -v openssl >/dev/null 2>&1 || fail "OpenSSL is required to verify the release."
command -v tar >/dev/null 2>&1 || apt-get install -y --no-install-recommends tar

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

# Локальный пакет рядом со скриптом (или в текущем каталоге) — приоритет.
tarball=""
for cand in "$(dirname -- "$0")/$PKG" "./$PKG"; do
	if [ -f "$cand" ]; then tarball=$cand; break; fi
done
if [ -z "$tarball" ]; then
	echo "==> release $BELKA_REPO ($BELKA_RELEASE): $PKG"
	if [ "$BELKA_RELEASE" = latest ]; then
		API="https://api.github.com/repos/$BELKA_REPO/releases/latest"
	else
		API="https://api.github.com/repos/$BELKA_REPO/releases/tags/$BELKA_RELEASE"
	fi
	url=$(curl -fsSL -H "User-Agent: belka-install" "$API" 2>/dev/null \
		| grep -o "\"browser_download_url\": \"[^\"]*$PKG\"" | head -1 | cut -d'"' -f4 || true)
	if [ -z "$url" ]; then
		if [ "$BELKA_RELEASE" = latest ]; then
			url="https://github.com/$BELKA_REPO/releases/latest/download/$PKG"
		else
			url="https://github.com/$BELKA_REPO/releases/download/$BELKA_RELEASE/$PKG"
		fi
	fi
	tarball="$work/$PKG"
	curl -fsSL "$url" -o "$tarball" || fail "Failed to download $url (is the release published?)"
fi

manifest_dir=$(dirname -- "$tarball")
if [ "$tarball" = "$work/$PKG" ]; then
    release_path="download/$BELKA_RELEASE"
    [ "$BELKA_RELEASE" != latest ] || release_path=latest/download
    for asset in release-manifest.json release-manifest.sig; do
        curl -fsSL --max-filesize 16384 \
            "https://github.com/$BELKA_REPO/releases/$release_path/$asset" -o "$work/$asset" ||
            fail "Failed to fetch $asset."
    done
fi
manifest="$manifest_dir/release-manifest.json"
signature="$manifest_dir/release-manifest.sig"
[ -s "$manifest" ] && [ -s "$signature" ] || fail "The package requires its signed release manifest."
cat > "$work/release-key.pem" <<'PEM'
-----BEGIN PUBLIC KEY-----
MCowBQYDK2VwAyEA38KkajKFkAA0ZkL+TFX5nr5MFApiGx+gzpZLerFseDQ=
-----END PUBLIC KEY-----
PEM
openssl base64 -d -A -in "$signature" -out "$work/signature.bin"
openssl pkeyutl -verify -pubin -inkey "$work/release-key.pem" -rawin \
    -in "$manifest" -sigfile "$work/signature.bin" >/dev/null || fail "Invalid release signature."
m_asset=$(sed -n 's/.*"asset":"\([^"]*\)".*/\1/p' "$manifest")
m_sha=$(sed -n 's/.*"sha256":"\([0-9a-f]*\)".*/\1/p' "$manifest")
m_size=$(sed -n 's/.*"size":\([0-9]*\).*/\1/p' "$manifest")
m_ver=$(sed -n 's/.*"version":"\([^"]*\)".*/\1/p' "$manifest")
[ "$m_asset" = "$PKG" ] && [ -n "$m_ver" ] &&
    { [ "$BELKA_RELEASE" = latest ] || [ "$BELKA_RELEASE" = "v$m_ver" ]; } &&
    [ "$(sha256sum "$tarball" | awk '{print $1}')" = "$m_sha" ] &&
    [ "$(wc -c < "$tarball" | tr -d ' ')" = "$m_size" ] || fail "The package does not match the signed manifest."

echo "==> unpacking $tarball"
tar -xzf "$tarball" -C "$work"
staged="$work/belka-clearnet-ubuntu24-x86_64"
[ -f "$staged/belka" ] && [ -f "$staged/install.sh" ] || fail "The package has no belka/install.sh — corrupted archive?"

if [ -n "$DOMAIN" ]; then
	echo "==> installing Belka for $DOMAIN"
	sh "$staged/install.sh" "$DOMAIN"
else
	echo "==> installing Belka (IP mode, tlswrap :8443)"
	BELKA_DOMAIN="" sh "$staged/install.sh"
fi

# APK для самообновления Android (/updates/android): сервер сам отдаёт свежую версию.
if [ -f "$staged/belka.apk" ]; then
	install -d -m 755 /var/lib/belka-clearnet/updates
	install -m 644 "$staged/belka.apk" /var/lib/belka-clearnet/updates/belka.apk
	if [ -f "$staged/android-latest.json" ]; then
		install -m 644 "$staged/android-latest.json" /var/lib/belka-clearnet/updates/android-latest.json
	fi
	systemctl restart belka-clearnet.service || true
	echo "Android APK for updates installed to /var/lib/belka-clearnet/updates/"
fi

echo "Done. The address and first-administrator code are printed by the installer above."
