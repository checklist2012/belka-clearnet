# Belka Clearnet

<img src="docs/logo.png" width="140" alt="Belka">

Belka 是自托管即时通讯与语音聊天：服务器运行在你的 VPS 或路由器，客户端为原生 Android 或网页。注册只需昵称与密码。

## 功能
- 三套主题：棕色 Belka UI（默认）、纯白强调的 OLED、绿色。方形几何与 Belka 风格复选框。
- 消息：连续消息堆叠、表情头像小气泡、时间位于气泡内、回应与可跳转原消息的回复。
- 通话：语音、摄像头与带声音的屏幕共享；默认 WebSocket 中继，WebRTC 可选。
- 昵称每小时可改一次，登录名不变；公开账号编号无空洞。
- 首位注册者成为管理员；管理员可在设置中一键从 GitHub 安装更新。

## VPS 安装
一条命令（不传域名则使用 8443 的 IP 模式）：
```sh
curl -fsSL https://raw.githubusercontent.com/checklist2012/belka-clearnet/main/install.sh | sh -s -- chat.example.org
```
脚本会自动配置 Caddy(HTTPS:443) 或 tlswrap(HTTPS:8443)、服务与更新。

## 更新
管理员设置 → «从 GitHub 安装更新»，服务器自动升级。

## 构建
```sh
sh scripts/build-clearnet.sh dist
```
产物：`dist/belka-clearnet-x86_64.tar.gz`。

## 目录
- `belka-0.1.0/` — Rust/axum/SQLite 服务端
- `tlswrap/` — IP 模式的 HTTPS 前端
- `deploy/install.sh` — 包内安装器

## 许可证
MIT。Belka 徽标属于项目。
