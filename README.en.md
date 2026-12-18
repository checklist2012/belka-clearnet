# Belka Clearnet

<img src="docs/logo.png" width="140" alt="Belka">

Belka is a self-hosted messenger and voice chat: the server runs on your VPS or router, the client is native Android or a browser. Registration needs only a nickname and password.

## Features
- Three themes: brown Belka UI (default), OLED with a fully white accent, green. Square geometry and Belka-styled checkboxes.
- Messages: stacking of consecutive posts, emoji avatar chips beside bubbles, time inside, reactions and replies with jump-to-original.
- Calls: voice, camera and screen sharing with audio; WebSocket relay by default, WebRTC optional.
- Nickname changes once per hour; login stays the same. Dense public account numbers.
- The first registered user becomes admin. Admin installs all GitHub updates with one button in settings.

## Install on VPS
One command (omit the domain for IP mode on 8443):
```sh
curl -fsSL https://raw.githubusercontent.com/checklist2012/belka-clearnet/main/install.sh | sh -s -- chat.example.org
```
It sets up Caddy for HTTPS:443 or tlswrap for HTTPS:8443, the service and updates.

## Update
Admin settings → “Install updates from GitHub” upgrades the server automatically.

## Build
```sh
sh scripts/build-clearnet.sh dist
```
Output: `dist/belka-clearnet-x86_64.tar.gz`.

## Layout
- `belka-0.1.0/` — Rust/axum/SQLite server
- `tlswrap/` — HTTPS front for IP mode
- `deploy/install.sh` — package installer

## License
MIT. Belka logo belongs to the project.
