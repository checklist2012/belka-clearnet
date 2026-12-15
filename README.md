# Belka Clearnet (VPS)

Belka для публичного VPS: тот же сервер и веб, что в Ygg-сборке, но с
фичей `watch` (совместный просмотр YouTube/VK/Rutube) и публикацией через
Caddy с настоящим TLS. На VPS также лежит APK Android-клиента —
сервер сам раздаёт его клиентам для самообновления (`/updates/android`).

## Быстрый деплой на чистый VPS

Debian/Ubuntu x86_64, root, DNS A-запись домена уже смотрит на VPS:

```sh
curl -fsSL https://raw.githubusercontent.com/<checklist2012>/belka-clearnet/main/install.sh | sh -s -- chat.example.org
```

Скрипт сам: определяет домен без вопросов (FQDN хоста → обратный DNS
основного IP; аргумент/`BELKA_DOMAIN` — вручную), ставит
`curl/ca-certificates` (apt), качает свежую версию
релиза с GitHub, ставит Caddy и openssl (если нет), создаёт
systemd-службу `belka-clearnet`, Caddy-конфиг для домена (HTTPS с
автовыпуском сертификата, редирект HTTP→HTTPS), генерирует код первого
администратора и кладётся в `/var/lib/belka-clearnet/updates/` APK
Android-клиента из пакета.

Домен можно задать env вместо аргумента: `BELKA_DOMAIN=chat.example.org`.

После установки:

- код первого администратора: `sudo cat /etc/belka-clearnet/env` — вводится при регистрации первого аккаунта;
- сайт: `https://<домен>/`;
- обновление сервиса: та же команда `install.sh` (скачает свежий релиз).

Настройка без правок файла (env):

- `BELKA_REPO=owner/belka-clearnet` — репозиторий релизов (в файле стоит заглушка `checklist2012/...`, замени при первом запуске).
- `BELKA_RELEASE=v1.2.3` — конкретная версия вместо `latest`.

## Сборка из исходников

Нужны: `sh`, `curl`, Rust (`cargo`). Zig докачивается скриптом в кэш:

```sh
sh scripts/build-clearnet.sh        # → dist/belka-clearnet-x86_64.tar.gz
```

APK для самообновления: `BELKA_APK_FILE=/путь/belka.apk` (рядом может лежать
`android-latest.json`) или `BELKA_APK_URL=https://.../belka.apk`.

Релиз собирает workflow `.github/workflows/build.yml` по тегу `v*`
(Rust + Zig на раннере, APK подтягивается из репозитория `belka-android`).

## Конфигурация

Сервис: `deploy/belka-clearnet.service` (DynamicUser, StateDirectory).

| Env | Где задаётся | Значение по умолчанию |
|---|---|---|
| `BELKA_ADDR` | unit | `127.0.0.1:18743` (за Caddy) |
| `BELKA_DATA_DIR` | unit | `/var/lib/belka-clearnet` |
| `BELKA_SECURE_COOKIE` | unit | `1` |
| `BELKA_ICE_SERVERS` | unit | `[]` (JSON-массив STUN/TURN) |
| `BELKA_BOOTSTRAP_CODE` | `/etc/belka-clearnet/env` | генерируется установщиком |
| `BELKA_ANDROID_APK` / `BELKA_UPDATE_DIR` | env службы | поиск APK: эти пути → `<data>/updates/belka.apk` → `/mnt/flash/belka.apk` |

Данные: `/var/lib/belka-clearnet/` (БД `belka.db`, `jwt.secret`, `voice/` — файлы голосовых, `updates/` — APK).

Порты наружу: 80/443 (Caddy). Сам Belka слушает только loopback.

## Обновления Android-клиентов

Сервер отдаёт клиентам свежую версию сам:

- `GET /updates/android` → `{versionCode, versionName, size, sha256}`.
- `GET /updates/android/belka.apk` → актуальный APK (потоком).
- Версия читается из `updates/android-latest.json`, если нет — из манифеста самого APK.

Сервер также отдаёт `GET /instances.json` — список инстансов для
Android и сайта (себя добавляет сам, остальные можно дописать файлом
`instances.json` в каталог данных: при первом старте сервер создаёт его
сам, с объяснениями формата внутри; общий список сервер сам подтягивает
с GitHub (`BELKA_INSTANCES_URL`, сырой instances.json репозитория
belka-android) при старте и раз в сутки и мёржит с локальными записями.
Примеры — для домена/IPv4 VPS в
`clearnet` и IPv6-адреса роутера в `ygg`). Выбор инстанса в интерфейсе —
функция Android-клиента; веб-версия открывается по прямому адресу.

Сайт раздаёт ту же ссылку в модалке «Мастерская» — адрес стабильный,
при каждом релизе Android достаточно обновить файл в `updates/`
(установщик и деплой-скрипт делают это из пакета автоматически).

## Чем Clearnet отличается от Ygg-сборки

- Фича `watch` **включена**: совместный просмотр только здесь.
- Публичный HTTPS через Caddy (Let's Encrypt), куки secure.
- Нет tlswrap/самоподписанного CA и нет Norka (медиатека живёт в роутерной сборке).

## Карта репозитория (для ИИ-агента)

- `belka-0.1.0/src/main.rs` — сервер: auth, сообщения (E2E), звонки/сигналинг,
  голосовые, патчноуты, `/updates/android*`.
- `belka-0.1.0/src/build.rs` + `web.rs` — встраивание/раздача статики.
- `belka-0.1.0/static/` — веб-клиент (`app.js`, `voice-ui.js`, `voice-media.js`,
  `crypto.js`, `watch.js`, `ui.js`, `sounds.js`, `directory.js`, `console.js`).
- `deploy/install.sh` — установка пакета в систему (Caddy, systemd, env).
- `deploy/belka-clearnet.service` — unit.
- `scripts/build-clearnet.sh` — сборка пакета из исходников (использует CI).
- `install.sh` — корневой one-shot деплой на голый VPS.

## Диагностика

`systemctl status belka-clearnet`, `journalctl -u belka-clearnet -f`,
`curl https://<домен>/updates/android`.

## Лицензия

Добавь сюда файл LICENSE по своему выбору при публикации репозитория.
