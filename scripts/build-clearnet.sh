#!/bin/sh
# Сборка Clearnet-пакета Belka (VPS x86_64, musl, с совместным просмотром):
#
#   sh scripts/build-clearnet.sh [каталог-результат]   # по умолчанию dist/
#
# Нужны: sh, curl (для zig, если его нет), Rust (cargo). Zig и обёртки
# кросс-компиляции скрипт делает сам в кэш ${BELKA_BUILD_CACHE:-~/.cache/belka-build}.
# APK Android-клиента для /updates/android кладётся внутрь пакета, если задан
# BELKA_APK_FILE (файл) или BELKA_APK_URL (прямая ссылка на belka.apk;
# android-latest.json ожидается рядом по тому же URL-пути).
set -eu

HERE=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
OUT="${1:-$HERE/dist}"
TARGET="${RUST_TARGET:-x86_64-unknown-linux-musl}"
CACHE="${BELKA_BUILD_CACHE:-$HOME/.cache/belka-build}"
WRAP="$CACHE/zig-wrappers"
STAGE="$OUT/belka-clearnet-ubuntu24-x86_64"

mkdir -p "$OUT" "$WRAP" "$STAGE"

if [ -n "${ZIG_BIN:-}" ] && [ -x "$ZIG_BIN" ]; then
	:
elif command -v zig >/dev/null 2>&1; then
	ZIG_BIN=$(command -v zig)
else
	case "$(uname -m)" in
		x86_64) zig_arch=x86_64 ;;
		aarch64|arm64) zig_arch=aarch64 ;;
		*) echo "Неподдерживаемая архитектура сборки: $(uname -m)" >&2; exit 1 ;;
	esac
	if [ ! -x "$CACHE/zig-$zig_arch-linux-0.15.2/zig" ]; then
		echo "==> скачиваем zig 0.15.2 в $CACHE"
		mkdir -p "$CACHE/dl"
		curl -fsSL "https://ziglang.org/download/0.15.2/zig-$zig_arch-linux-0.15.2.tar.xz" \
			-o "$CACHE/dl/zig.tar.xz"
		tar -xJf "$CACHE/dl/zig.tar.xz" -C "$CACHE"
	fi
	ZIG_BIN="$CACHE/zig-$zig_arch-linux-0.15.2/zig"
fi
export ZIG_BIN
# Обёртки поверх zig (логика проверена локальными сборками):
# cc режет --target=...-unknown-linux-musl (cc-rs), ld фильтрует GCC-аргументы rustc
# и зовёт lld с нужной эмуляцией.
gen_wrappers() {
	for arch in "$@"; do
		case $arch in
			x86_64) emulation=elf_x86_64 ;;
			aarch64) emulation=aarch64elf ;;
		esac
		cat > "$WRAP/$arch-cc" <<EOF2
#!/bin/bash
args=()
skip=0
for a in "\$@"; do
  if [ "\$skip" = 1 ]; then skip=0; continue; fi
  case "\$a" in
    --target=*) ;;
    --target) skip=1 ;;
    *) args+=("\$a") ;;
  esac
done
exec "$ZIG_BIN" cc -target $arch-linux-musl "\${args[@]}"
EOF2
		cat > "$WRAP/$arch-ld" <<EOF2
#!/bin/bash
args=()
for arg in "\$@"; do
  case "\$arg" in
    -Wl,*) IFS=, read -ra forwarded <<< "\${arg#-Wl,}"; args+=("\${forwarded[@]}");;
    -nostartfiles|-nodefaultlibs|-no-pie|-m64|-fuse-ld=*) ;;
    -static-pie) args+=(-static -pie --no-dynamic-linker);;
    *) args+=("\$arg");;
  esac
done
exec "$ZIG_BIN" ld.lld -m $emulation "\${args[@]}"
EOF2
		chmod +x "$WRAP/$arch-cc" "$WRAP/$arch-ld"
	done
}
gen_wrappers x86_64
printf '#!/bin/sh\nexec "%s" ar "$@"\n' "$ZIG_BIN" > "$WRAP/zig-ar"
chmod +x "$WRAP/zig-ar"

export CC_x86_64_unknown_linux_musl="${CC_x86_64_unknown_linux_musl:-$WRAP/x86_64-cc}"
export AR_x86_64_unknown_linux_musl="${AR_x86_64_unknown_linux_musl:-$WRAP/zig-ar}"
export CARGO_TARGET_X86_64_UNKNOWN_LINUX_MUSL_LINKER="${CARGO_TARGET_X86_64_UNKNOWN_LINUX_MUSL_LINKER:-$WRAP/x86_64-ld}"
if ! command -v cargo >/dev/null 2>&1 && [ -n "${RUSTC:-}" ] && [ -x "$RUSTC" ]; then
	export PATH="$(dirname "$RUSTC"):$PATH"
fi
command -v cargo >/dev/null 2>&1 || { echo "Нужен cargo (Rust). Поставь: https://rustup.rs" >&2; exit 1; }

echo "==> belka (Clearnet: фича watch включена)"
(
	cd "$HERE/belka-0.1.0"
	cargo build --release --target "$TARGET"
)
cp "$HERE/belka-0.1.0/target/$TARGET/release/belka" "$STAGE/belka"

echo "==> tlswrap (HTTPS-фронт для IP-режима на :8443)"
(
	cd "$HERE/tlswrap"
	cargo build --release --target "$TARGET"
)
cp "$HERE/tlswrap/target/$TARGET/release/tlswrap" "$STAGE/tlswrap"
VER=$(sed -n 's/^const SERVER_VERSION: &str = "\([^"]*\)";/\1/p' "$HERE/belka-0.1.0/src/main.rs" | head -1)
[ -n "$VER" ] && printf '%s' "$VER" > "$STAGE/version.txt"
cp "$HERE/deploy/install.sh" "$HERE/deploy/belka-clearnet.service" "$HERE/deploy/belka-clearnet-tlswrap.service" "$HERE/deploy/updater-clearnet.sh" "$HERE/deploy/belka-updater.service" "$HERE/deploy/belka-updater.timer" "$STAGE/"
chmod 755 "$STAGE/belka" "$STAGE/tlswrap"

echo "==> Android APK для /updates/android"
if [ -n "${BELKA_APK_FILE:-}" ] && [ -f "$BELKA_APK_FILE" ]; then
	cp "$BELKA_APK_FILE" "$STAGE/belka.apk"
	[ -f "$(dirname "$BELKA_APK_FILE")/android-latest.json" ] \
		&& cp "$(dirname "$BELKA_APK_FILE")/android-latest.json" "$STAGE/android-latest.json" || true
elif [ -n "${BELKA_APK_URL:-}" ]; then
	curl -fsSL "$BELKA_APK_URL" -o "$STAGE/belka.apk"
	curl -fsSL "$(dirname "$BELKA_APK_URL")/android-latest.json" -o "$STAGE/android-latest.json" || true
else
	echo "    APK не задан (BELKA_APK_FILE/BELKA_APK_URL) — пакет без него, /updates/android будет пустой." >&2
fi

tar -cf - -C "$OUT" belka-clearnet-ubuntu24-x86_64 | gzip -9 -n > "$OUT/belka-clearnet-x86_64.tar.gz"

#Self-extracting VPS installer (.run) — один файл вместо tar.gz + отдельного install.sh.
RUN="$OUT/belka-clearnet-vps-x86_64.run"
cat > "$RUN" <<'STUB'
#!/bin/sh
# Самораспаковывающийся установщик Belka Clearnet (VPS x86_64).
# sh ЭТОТ_ФАЙЛ --check  — посмотреть содержимое без установки.
# sh ЭТОТ_ФАЙЛ [домен]  — установка; BELKA_MODE=ip для IP-режима.
set -eu
arg="${1:-}"
case "$arg" in ''|--check) ;; *) echo "Usage: sh $0 [--check] [domain]" >&2; exit 2 ;; esac
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT INT TERM
line=$(awk '/^__PAYLOAD__$/{print NR + 1; exit}' "$0")
[ -n "$line" ] || { echo "архив .run не найден" >&2; exit 1; }
tail -n "+$line" "$0" > "$tmp/payload.tar.gz"
tar -xzf "$tmp/payload.tar.gz" -C "$tmp"
if [ "$arg" = --check ]; then
    find "$tmp" -type f ! -name payload.tar.gz | sed "s,^$tmp/,," | sort
    exit 0
fi
sh "$tmp/belka-clearnet-ubuntu24-x86_64/install.sh" "$@"
exit 0
__PAYLOAD__
STUB
cat "$OUT/belka-clearnet-x86_64.tar.gz" >> "$RUN"
chmod 755 "$RUN"
echo "Готово: $RUN"
ls -lh "$RUN"
