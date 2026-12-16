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
PKG=belka-clearnet-x86_64.tar.gz

fail() { echo "Ошибка: $*" >&2; exit 1; }

[ "$(id -u)" = 0 ] || fail "Запусти от root (sudo sh install.sh ...)."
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
	printf 'Домен Belka (например, chat.example.org): '
	read -r DOMAIN
fi
if [ -z "$DOMAIN" ]; then
	echo "Домен не определился — поставлю Belka в IP-режиме: HTTPS на :8443 (tlswrap), сертификат установщик выпустит сам."
fi
case "$(uname -m)" in
	x86_64) ;;
	*) fail "Нужен x86_64 VPS, у тебя: $(uname -m)" ;;
esac
if [ -r /etc/os-release ]; then
	. /etc/os-release
	case "${ID:-} ${ID_LIKE:-}" in
		*debian*|*ubuntu*) ;;
		*) fail "Нужен Debian/Ubuntu (у тебя: ${ID:-неизвестно})." ;;
	esac
fi

export DEBIAN_FRONTEND=noninteractive
command -v curl >/dev/null 2>&1 || { apt-get update && apt-get install -y --no-install-recommends curl ca-certificates; }
command -v openssl >/dev/null 2>&1 || apt-get install -y --no-install-recommends openssl || true
command -v tar >/dev/null 2>&1 || apt-get install -y --no-install-recommends tar

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

# Локальный пакет рядом со скриптом (или в текущем каталоге) — приоритет.
tarball=""
for cand in "$(dirname -- "$0")/$PKG" "./$PKG"; do
	if [ -f "$cand" ]; then tarball=$cand; break; fi
done
if [ -z "$tarball" ]; then
	echo "==> релиз $BELKA_REPO ($BELKA_RELEASE): $PKG"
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
	curl -fsSL "$url" -o "$tarball" || fail "Не удалось скачать $url (релиз опубликован?)"
fi

echo "==> распаковываю $tarball"
tar -xzf "$tarball" -C "$work"
staged="$work/belka-clearnet-ubuntu24-x86_64"
[ -f "$staged/belka" ] && [ -f "$staged/install.sh" ] || fail "В пакете нет belka/install.sh — архив повреждён?"

if [ -n "$DOMAIN" ]; then
	echo "==> установка Belka для $DOMAIN"
	sh "$staged/install.sh" "$DOMAIN"
else
	echo "==> установка Belka (IP-режим, tlswrap :8443)"
	BELKA_DOMAIN="" sh "$staged/install.sh"
fi

# APK для самообновления Android (/updates/android): сервер сам отдаёт свежую версию.
if [ -f "$staged/belka.apk" ]; then
	install -d -m 700 /var/lib/belka-clearnet/updates
	install -m 644 "$staged/belka.apk" /var/lib/belka-clearnet/updates/belka.apk
	if [ -f "$staged/android-latest.json" ]; then
		install -m 644 "$staged/android-latest.json" /var/lib/belka-clearnet/updates/android-latest.json
	fi
	systemctl restart belka-clearnet.service || true
	echo "Android APK для обновлений установлен в /var/lib/belka-clearnet/updates/"
fi

echo "Готово. Адрес(а) и код первого администратора напечатаны установщиком выше."
