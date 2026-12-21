<p align="center">
  <img src="docs/logo.png" width="140" alt="Belka">
</p>

<h1 align="center">Belka</h1>

<p align="center">
  <strong>An open-source Discord alternative that you run yourself — on your own VPS.</strong><br>
  Chats and servers with channels, voice and video calls, synchronized watch-together
  and end-to-end encrypted messages. One binary, one SQLite database, zero external services.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Rust-axum%20%2B%20SQLite-8a5a2b?style=flat-square" alt="Rust">
  <img src="https://img.shields.io/badge/real--time-WebSocket%20%2B%20WebRTC-2b6cb0?style=flat-square" alt="WebSocket + WebRTC">
  <img src="https://img.shields.io/badge/E2E-ECDH%20%2B%20AES--GCM-276749?style=flat-square" alt="E2E">
  <img src="https://img.shields.io/badge/platform-VPS%20%2F%20OpenWrt%20%2F%20Android-718096?style=flat-square" alt="Platforms">
</p>

<p align="center"><a href="README.md">Русский</a> · <strong>English</strong> · <a href="README.zh.md">中文</a> · <a href="README.hi.md">हिन्दी</a></p>

> **Can't install it manually?** Just ask your AI agent to do the installation following this README.
> This document is written as a literal step-by-step instruction: commands, expected results and checks —
> an agent should be able to understand it and bring the installation to a working site.

Belka is a messenger and voice chat on par with Discord, but fully yours:
the server runs on your hardware (a VPS or a home router), not on someone
else's cloud. Registration needs only a nickname and a password — no e-mail,
no phone number. Below: what Belka can do from a user's perspective first,
then the architecture and the self-deploying installer.

## Features
- **UI in four languages** — Russian, English, Chinese and Hindi; the language follows your system locale or can be picked in settings.
- **Server call invitations** — invite a friend from a server voice channel; they get an accept/decline prompt and joining puts them straight into the server and that voice call. Group invites now honestly say “Invitation sent to the group!”.
- **Three interface themes** — brown Belka (default), green and blue; square geometry and Belka-styled checkboxes. Pick the theme in settings; it applies instantly.
- **A cleaner chat** — reactions and replies with jump-to-original, emoji avatar chips beside bubbles, date and time (`18.12.26 10:12`) inside the bubble, consecutive posts from one author stacked without repeating the nickname.
- **Instance protections** — at most two accounts per IP (IPv4 on Clearnet, IPv6 on Yggdrasil), the first registered user becomes admin with no code, and the nickname can change once an hour. The “Invisible” status hides your presence from others.
- **One-click updates** — the admin presses “Install updates from GitHub” in the web or Android settings and the server upgrades itself; no manual VPS scripts.
- **Web hardening** — Content-Security-Policy, cookies with HttpOnly/SameSite=Strict, Origin validation and protection against open redirects on the HTTP port.
- **Admin limits & cleanup** — a Belka administrator tunes instance limits (message length, messages per chat before wipe, channels, voice, groups), toggles weekly auto-cleanup and can wipe all messages now; same in Android.
- **Two call transports** — WebSocket media relay (primary, works everywhere including Yggdrasil) and WebRTC (P2P, enabled by an administrator; SDP/ICE go through `voice_signal`, with automatic fallback to the relay).
- **Server auto-updates**: the VPS and router check GitHub daily and install fresh releases themselves; the administrator sees an update reminder and can press "Check GitHub updates now".

- **Servers, channels and direct messages** — like Discord: text channels,
  voice rooms, roles with permissions (`manage_server`, `manage_channels`,
  kick/ban, etc.), friends with nickname search, invite links.
- **End-to-end encryption (E2E)** — messages are encrypted on the sender's device
  and decrypted on the recipient's device. The server only stores ciphertext.
- **1-to-1 and group calls** (up to 20 people): voice, camera, screen sharing
  **with sound**, in both directions between browser and Android. A call survives
  a minimized tab or a locked phone screen.
- **Watch-together** (Clearnet build only): YouTube, VK Video and Rutube in sync
  for everyone — the host controls pause and seeking.
- **Voice messages** up to 30 seconds — in direct chats only; deleted from the
  server after the recipient listens to them.
- **Files** — attachments go to an GoFile file host (no registration);
  the chat gets a link card, with a warning for senders you don't know.
- **Native Android client** ([belka-android](https://github.com/checklist2012/belka-android)) —
  the server serves it updates by itself; no manual reinstalls.
- **Patch notes** ("What's new") right in the UI, badges on request, a sponsor badge.
- **Minimal infrastructure**: one static binary + one SQLite file.
  No Redis, Postgres or queues — runs on a cheap VPS.
- **An economical server**: attachments are not stored on the server (links only),
  voice messages are deleted after listening, message history is limited to the
  last 100 — there is almost nothing to fill your disk with.

## What's new in 2.59
- **Smoother calls without traffic growth:** the web client encodes camera and screen sharing up to 30 fps with an adaptive byte budget (camera 280 KB/s, screen 240 KB/s): JPEG quality drops first, excess frames are skipped, and static scenes are still never encoded.
- **Screen-sharing reactions removed** from the web client and the server WebSocket handler; chat message reactions remain.
- **Convenient call invitations:** the Add friend to call button now works in server voice channels and DM/group calls; a friend picker replaces the raw username prompt (like Android), and invitations can be accepted in one tap on web, Android and desktop.
- **Belka Workshop:** added the PC client (Windows/macOS/Linux) linking to the download site <https://checklist2012.github.io/belka-yggdrasil/>.
- **Security:** audio MIME allowlist and sandbox CSP for voice notes, real APK SHA-256 verification when serving updates, login username-enumeration protection (dummy Argon2), voice-upload rate limit, 0600 permissions for the GitHub token file, extra security headers and `badge_url` validation.
- **Performance:** conversation list in two SQL queries, events broadcast as `Arc<str>` without per-subscriber string copies, tuned SQLite indexes and cache.

- **People search:** by nickname/name, by emoji avatar (e.g. “панда” or “panda” finds 🐼) and by registration number `#1`, `#2`…; the number is shown in results.
## Screenshots

<table>
  <tr>
    <td width="50%"><img src="docs/screenshots/web-login.png" alt="Belka login screen"><br><sub>Login screen: nickname and password only, no e-mail or phone</sub></td>
    <td width="50%"><img src="docs/screenshots/web-chat.png" alt="Belka chat"><br><sub>End-to-end encrypted direct chat — messages arrive instantly</sub></td>
  </tr>
  <tr>
    <td width="50%"><img src="docs/screenshots/web-call.png" alt="Belka video call"><br><sub>Call UI: video call participant tiles, microphone, camera, screen and audio sharing</sub></td>
    <td width="50%"><img src="docs/screenshots/web-incoming.png" alt="Belka incoming call"><br><sub>Call UI: incoming call one-click answer; other devices of the same account stop ringing</sub></td>
  </tr>
</table>

These are live screenshots of a real build: two users in two browsers, a real call between them.

## How it works

The short answer "WebSocket + WebRTC" is almost true, with one nuance about call media.

```
┌──────────────┐   HTTPS / REST    ┌────────────────────┐
│ Browser      │ ────────────────► │ Belka (Rust, axum) │──► SQLite (belka.db)
│ Android      │                   │                    │
│              │ ◄── WebSocket ─── │ events, presence,  │
└──────────────┘   (one socket)    │ signaling, media   │
                                   └────────────────────┘
```

### Transport and events: one WebSocket

After login the client opens **one WebSocket connection** and everything live
goes over it: new messages, presence, reactions, call signaling, watch-together
state. Plain HTTPS REST requests are only for the initial state fetch, sending
messages, files and voice messages. A dropped connection is healed by the client
itself: reconnect, catch up, even restore a call screen if you pressed "answer"
while the socket was down.

### Encryption: E2E with ECDH + AES-GCM

- Registration generates an **ECDH P-256** identity key pair on the device.
- The password becomes a key via **PBKDF2-SHA-256 (600,000 iterations)**:
  it derives a `login_secret`; only its **Argon2id** hash is stored on the server.
- The private key is wrapped with an AES-GCM-256 key derived from the password
  and stored on the server encrypted — the server cannot read it without the password.
- Every conversation has its own key; messages are encrypted with AES-GCM-256
  on the device, and a new member does not receive keys for the old history.

Result: a stolen server database or backup does not reveal your correspondence.

### Calls: two transports — WebSocket relay and WebRTC

Call media (microphone, camera, screen share, screen audio) by default goes as
**binary frames through a separate WebSocket `/voice-media/{id}` and the server media relay**:
the server splits audio (PCM 24 kHz) and video (JPEG frames) lanes, fans them
out, cuts silence with a VAD gate and skips unchanged screen frames. This works
where classic WebRTC cannot punch through NAT/firewalls — including the
Yggdrasil mesh network.

Set `BELKA_MEDIA_TRANSPORT=webrtc` and clients switch to classic **WebRTC
peer-to-peer** (ICE servers are handed out only when `BELKA_ICE_SERVERS` /
`BELKA_TURN_BIND` is set; the VPS has none by default). Signaling is WebSocket
in both modes.
If WebRTC fails, the client stays on the WebSocket relay (and can switch back).

### Watch-together (this build only)

The server holds the viewing session: the video link, position and pause state.
The host pauses or seeks — the event flies to everyone over WebSocket and each
client moves its embedded player (YouTube / VK Video / Rutube). The video stream
itself is fetched by clients directly from the platforms; the server never
proxies it.

### Other details

- **Authentication** — JWT in an `HttpOnly; SameSite=Strict; Secure` cookie.
- **Database** — SQLite, migrations on startup; data (DB, voice files, APK updates)
  lives in one directory, `/var/lib/belka-clearnet/`.
- **Attachments** do not pass through the server: the client uploads them to GoFile
  (connectivity check, upload progress); the chat gets a link card.
- **Android updates** — the server answers `GET /updates/android` and serves the APK;
  the client checks on login and offers the update.
- **Instance list** — `GET /instances.json`: the server adds itself and pulls the
  common list from GitHub once a day (env `BELKA_INSTANCES_URL`).

---

## Installation on a VPS — step by step

### Step 0. What you need

- An **x86_64** VPS or dedicated server, Debian 11+ or Ubuntu 22.04+
  (tested; any modern Debian/Ubuntu works).
- **Root SSH access** (`ssh root@SERVER_IP`).
- **A domain name — optional.** With a domain the installer sets up Caddy on
  **443** with a free Let's Encrypt certificate. Without a domain (or if DNS is
  not ready yet) the installer puts Belka on **8443** via its own `tlswrap`:
  it generates the certificate for this server's IP by itself, and you only
  need to trust its CA on your devices once.
- Free ports **80/443** (domain mode) or **8443** (IP mode). Nothing else is
  exposed: Belka itself listens only on `127.0.0.1:18743`, fronted by Caddy or tlswrap.

Minimum resources: 1 CPU and 512 MB RAM are enough for a small company;
calls barely load the CPU and the server never transcodes video.

### Step 1. (Domain only) Point the domain at the VPS

Skip this step if you chose IP mode (8443) or don't have a domain yet:
the installer picks the mode by itself.

Create a DNS `A` record for the domain pointing at the server IP at your
registrar/hosting DNS panel. Then check from any machine that it resolves:

```sh
dig +short chat.example.org        # must print your VPS IP
# no dig?  getent hosts chat.example.org  also works
```

If it prints something else or nothing — wait for DNS propagation
(usually minutes, sometimes up to an hour) and retry. If DNS is not ready,
the installer will not fail: it installs Belka in IP mode on 8443, and you
can add the domain later by re-running it.

### Step 2. Run the installer — one command

As root on the VPS, run exactly one of these (they do the same thing;
only the HTTPS mode differs):

```sh
# A) with a domain (Caddy on 443, Let's Encrypt certificate):
curl -fsSL https://raw.githubusercontent.com/checklist2012/belka-clearnet/main/install.sh | sh -s -- chat.example.org

# B) by plain IP (tlswrap on 8443, certificate generated by the installer itself):
curl -fsSL https://raw.githubusercontent.com/checklist2012/belka-clearnet/main/install.sh | sh

# C) force IP mode even if a domain was auto-detected:
export BELKA_MODE=ip
curl -fsSL https://raw.githubusercontent.com/checklist2012/belka-clearnet/main/install.sh | sh
```

Breakdown: `curl -fsSL …` downloads the installer script from GitHub;
`| sh -s -- domain` runs it with the domain as an argument. Without a domain
the installer tries to detect it itself (host FQDN → reverse DNS of the primary
IP); detected and DNS already points at the VPS → domain mode, otherwise → IP
mode on 8443. With a terminal it asks one question — the HTTPS mode; without a terminal it runs unattended.

### Step 3. Wait for the installer to finish

It does everything itself, in order:

1. `apt-get update` and installs `curl`, `ca-certificates`, and if missing —
   `caddy` and `openssl`.
2. Downloads the freshest release of this repository from GitHub (the Belka
   binary, the systemd unit, a fresh Android APK).
3. Creates the `belka-clearnet` system service (dedicated user, data in
   `/var/lib/belka-clearnet`) and starts it.
4. HTTPS, by the chosen mode:
   - domain: writes the Caddy config, obtains a Let's Encrypt certificate
     on 443 and an HTTP→HTTPS redirect;
   - IP: generates a self-signed certificate for this server's IP/domain
     (`tlswrap -init-hosts …`), installs the HTTPS-front service on **8443**
     and opens the port in ufw if ufw is active. The CA to trust on devices
     is at `/etc/belka-clearnet/tls/ca.crt`.
5. Generates the **first administrator code** and writes it to
   `/etc/belka-clearnet/env` (`BELKA_BOOTSTRAP_CODE`) — you will need it
   when registering the very first account.
6. Puts the Android APK into `/var/lib/belka-clearnet/updates/` so the server
   can hand it to clients for self-updates.

This usually takes 1–3 minutes. At the end the installer prints the site address.

### Step 4. Register the first account (the administrator)

```sh
sudo cat /etc/belka-clearnet/env
```

Find the `BELKA_BOOTSTRAP_CODE=…` line — that is your code (save it; it is
shown nowhere else). Then:

1. Open `https://chat.example.org` (or `https://IP:8443`) in a browser.
2. Enter a nickname and password, and the copied code into the third field
   ("First administrator code").
3. Click **"Register"**. The first account becomes the administrator:
   it can manage roles, the server, and review badge requests.

Later registrations need no code. No e-mail or phone number required at all.

### Step 5. Verify everything works

```sh
systemctl status belka-clearnet --no-pager        # service active (running)
curl -I https://chat.example.org                  # domain mode: HTTP/2 200
curl -k -I https://SERVER_IP:8443                 # IP mode: 200 (-k until the CA is trusted)
curl -s https://chat.example.org/updates/android  # JSON with the Android APK version
```

If the site doesn't open, look at `journalctl -u belka-clearnet -f` (live service
log) and, depending on the mode, `journalctl -u caddy -f` or
`journalctl -u belka-clearnet-tlswrap -f`.

### Step 6. Install the Android client (optional)

On the site click the **"Workshop"** button (hammer with a pencil in the left
column) — there is an APK download button. Or directly:
`https://chat.example.org/updates/android/belka.apk`.
The client then updates itself from this same server.

## Updating

The same command as in Step 2 (no domain needed — the mode is detected again,
the issued certificate and Caddy config are not recreated needlessly):
the installer downloads the freshest release and replaces the binary;
the database and data are untouched:

```sh
curl -fsSL https://raw.githubusercontent.com/checklist2012/belka-clearnet/main/install.sh | sh -s -- chat.example.org
```

A specific version instead of the freshest — env before the command:
`export BELKA_RELEASE=v2.54` then the same command (export first, because
`VAR=x curl … | sh` would only apply the variable to `curl`).

The installer also sets up a daily GitHub auto-updater (a systemd timer on the VPS, cron on the router): new releases are pulled and installed automatically. Turn it off with the "Server auto-update from GitHub" checkbox in the admin settings.

The updater reads its setting from the data directory (`auto-update`): `0` disables it. A private repository needs a fine-grained PAT (this repo only, Contents: Read-only): put it in `/etc/belka-clearnet/github-token` (VPS) or `/etc/belka/github-token` (router), mode 600, for auto-update; the admin force-check button reads `<data>/github-token` or the `BELKA_GITHUB_TOKEN` env var. Without a token a private repo is skipped; the reason is in `journalctl -u belka-updater` (VPS) or `/tmp/belka-updater.log` (router). The force-check button ignores the 1-hour response cache.

## Manual installation from sources

If you need your own binary (different architecture, a fork, an audit):

```sh
# 1. Clone the repository
git clone https://github.com/checklist2012/belka-clearnet.git
cd belka-clearnet

# 2. Install Rust (if missing) — the official rustup installer
curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y
export PATH="$HOME/.cargo/bin:$PATH"

# 3. Build the package (zig for cross-compilation is downloaded by the script itself)
BELKA_APK_FILE=$HOME/belka.apk sh scripts/build-clearnet.sh
#    → dist/belka-clearnet-x86_64.tar.gz (binary + APK + install.sh + unit)
```

`BELKA_APK_FILE` is optional: without it the package is built without an APK
and `/updates/android` stays empty until a file appears in `updates/`.
An `android-latest.json` (version and SHA-256) may sit next to the APK file —
the script picks it up by itself.

Then unpack and run the same installer from the package (a domain argument is
welcome but not required — without it, it picks IP mode on 8443 itself):

```sh
tar -xzf dist/belka-clearnet-x86_64.tar.gz
cd belka-clearnet-ubuntu24-x86_64
sudo sh install.sh chat.example.org     # or simply: sudo sh install.sh
```

The following steps (administrator code, registration, checks) are the same
as Steps 4–6 above.

The GitHub release is built by the workflow `.github/workflows/build.yml` on a
`v*` tag (Rust + Zig on the runner, the APK is pulled from the `belka-android`
repository).

## Configuration

Service: `deploy/belka-clearnet.service` (DynamicUser, StateDirectory);
IP-mode front: `deploy/belka-clearnet-tlswrap.service`.

| Env | Where set | Default |
|---|---|---|
| `BELKA_ADDR` | unit | `127.0.0.1:18743` (behind Caddy/tlswrap) |
| `BELKA_DATA_DIR` | unit | `/var/lib/belka-clearnet` |
| `BELKA_SECURE_COOKIE` | unit | `1` |
| `BELKA_ICE_SERVERS` | unit | `[]` (JSON array of STUN/TURN for WebRTC mode) |
| `BELKA_MEDIA_TRANSPORT` | service env | `websocket` (or `webrtc`) |
| `BELKA_BOOTSTRAP_CODE` | `/etc/belka-clearnet/env` | generated by the installer |
| `BELKA_MODE` (install-time) | installer env | `auto` (`domain` = Caddy:443, `ip` = tlswrap:8443) |
| `BELKA_ANDROID_APK` / `BELKA_UPDATE_DIR` | service env | APK search: these paths → `<data>/updates/belka.apk` → `/mnt/flash/belka.apk` |

Data: `/var/lib/belka-clearnet/` (DB `belka.db`, `jwt.secret`, `voice/` — voice
message files, `updates/` — APK).

Ports exposed: 80/443 (Caddy) or 8443 (tlswrap). Belka itself listens on loopback only.

## How Clearnet differs from the Ygg build

- The `watch` feature is **enabled**: watch-together lives only here.
- Public HTTPS: Caddy + Let's Encrypt on 443 by domain, or its own `tlswrap`
  on 8443 with an auto-generated certificate by IP — the installer decides
  (env `BELKA_MODE`); secure cookies in both modes.

The Ygg variant for home routers without a public IP is the
[belka-yggdrasil](https://github.com/checklist2012/belka-yggdrasil) repository;
the Android client is
[belka-android](https://github.com/checklist2012/belka-android).

## Instances: how to add your server to the selection list

The server already serves itself at `GET /instances.json`. Extra servers can be added
three ways (full guide in the belka-android repository, "How to add your instance"):
a line in the `instances.json` of its own repository (Clearnet — belka-clearnet,
Ygg — belka-yggdrasil; every client sees it; servers pull it at startup and daily); the `instances.json` file in the server's data
directory (VPS: `/var/lib/belka-clearnet/`, router: `/etc/belka/data/`; created
automatically at first start, extra addresses are merged with the GitHub list and
file changes invalidate the cache automatically (no restart needed)); and adding an address manually on the phone.
Format: `{"name": "...", "url": "https://..."}`; for Ygg — `https://[IPv6]:8443`
in square brackets.

## Repository map (for AI agents)

- `belka-0.1.0/src/main.rs` — the server: auth, messages (E2E), calls/signaling,
  voice messages, patch notes, `/updates/android*`.
- `belka-0.1.0/src/build.rs` + `web.rs` — embedding/serving of static assets.
- `belka-0.1.0/src/calls.rs` — call state (ringing/active, 60 s grace).
- `belka-0.1.0/src/voice_media.rs` — the binary WebSocket media relay for calls.
- `belka-0.1.0/src/watch.rs` — watch-together (Clearnet build only).
- `belka-0.1.0/static/` — the web client (`app.js`, `voice-ui.js`, `voice-media.js`,
  `crypto.js`, `watch.js`, `ui.js`, `sounds.js`, `directory.js`, `console.js`).
- `deploy/install.sh` — installation of the package into the system (Caddy/tlswrap,
  systemd, env).
- `deploy/belka-clearnet.service` — the server unit; `deploy/belka-clearnet-tlswrap.service`
  — the HTTPS-front unit on 8443 (IP mode).
- `tlswrap/` — the HTTPS-front utility with a self-signed CA (the same crate as on the router).
- `scripts/build-clearnet.sh` — building the package from sources (used by CI).
- `install.sh` — the root one-shot deployment onto a bare VPS.
- `docs/screenshots/` — UI screenshots for this README.

## Diagnostics

`systemctl status belka-clearnet`, `journalctl -u belka-clearnet -f`,
`curl https://<domain>/updates/android`.

## Support the Belka developers

If Belka is useful to you, you can support its creators and developers directly (this is not the instance sponsor badge — that one is configured by the owner of your server):

- BTC: `bc1qtt67fvj2r8g9u60dxnlvp9q7h4r4cctl0ar7vp`
- ETH: `0x09a404df79d3521e6a317d8a455416e442b0a8a9`
- USDT (TRC-20): `TBz6d1yGetZfkA9a4C1KphKYtTTjnTS5Zx`

## License

MIT — see the `LICENSE` file at the repository root.


---

### Current transport state (correction of older documentation)

Belka has **two working call transports**, not "WebSocket plus an experimental checkbox":

1. **WebSocket relay** — primary path. The control channel `/ws` carries chat events and signaling; media uses a separate WebSocket `/voice-media/{id}` with binary frames (8-byte target id + 1-byte kind + 12-byte IV + AES-GCM). The server splits audio (0/3) and video (1/2), gates silence, drops stale frames, never buffers. Works over Yggdrasil without port forwarding.
2. **WebRTC** — second path, enabled by an administrator via `media_transport = webrtc` (env `BELKA_MEDIA_TRANSPORT`). SDP/ICE travel inside `voice_signal` as `signal.rtc`. `/rtc-config` provides ICE servers (default STUN, router TURN). On Android WebRTC is receive-only (`caps{send:false,recv:true}`): the microphone always goes over the relay to avoid double audio. If WebRTC fails, the client stays on the relay.

Signaling in both modes is `/ws`. Media is **not** on the same socket.
