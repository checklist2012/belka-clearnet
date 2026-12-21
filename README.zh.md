<p align="center">
  <img src="docs/logo.png" width="140" alt="Belka">
</p>

<h1 align="center">Belka</h1>

<p align="center">
  <strong>一套由您自己部署在 VPS 上的开源 Discord 替代品。</strong><br>
  聊天与服务器频道、语音与视频通话、同步共同观看以及端到端加密消息。
  一个二进制文件、一个 SQLite 数据库、零外部服务。
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Rust-axum%20%2B%20SQLite-8a5a2b?style=flat-square" alt="Rust">
  <img src="https://img.shields.io/badge/real--time-WebSocket%20%2B%20WebRTC-2b6cb0?style=flat-square" alt="WebSocket + WebRTC">
  <img src="https://img.shields.io/badge/E2E-ECDH%20%2B%20AES--GCM-276749?style=flat-square" alt="E2E">
  <img src="https://img.shields.io/badge/platform-VPS%20%2F%20OpenWrt%20%2F%20Android-718096?style=flat-square" alt="Platforms">
</p>

<p align="center"><a href="README.md">Русский</a> · <a href="README.en.md">English</a> · <strong>中文</strong> · <a href="README.hi.md">हिन्दी</a></p>

> **无法手动安装？** 直接让您的 AI 助手按照本 README 执行安装即可。
> 本文档写成了逐字逐步的说明：命令、预期结果和检查方法一应俱全——
> 助手应当能理解并把安装完成到网站可正常打开为止。

Belka 是一款与 Discord 相当的即时通讯与语音聊天软件，但完全属于您自己：
服务器运行在您自己的硬件（VPS 或家用路由器）上，而不是他人的云端。
注册只需要昵称和密码，不需要邮箱和手机号。下面先从使用者角度介绍
Belka 能做什么，然后再讲架构和自部署安装脚本。

## 功能
- **四语言界面**——俄语、英语、中文、印地语；语言随系统区域自动选择，也可在设置中手动切换。
- **服务器通话邀请**——从服务器语音频道邀请好友，对方收到接受/拒绝提示，接受后自动加入服务器和该语音通话。群组邀请现在明确显示「已发送加入群组的邀请！」。
- **三套界面主题**——棕色 Belka（默认）、绿色、蓝色；方形几何与 Belka 风格复选框。在设置中切换，立即生效。
- **更清爽的聊天**——回应与可跳转原消息的回复、表情头像小气泡、气泡内显示日期与时间（`18.12.26 10:12`）、同一用户的连续消息堆叠而不重复昵称。
- **实例保护**——每个 IP 最多两个账号（Clearnet 用 IPv4，Yggdrasil 用 IPv6），首位注册者无需代码即成为管理员，昵称每小时可改一次。「隐身」状态对其他人隐藏在线状态。
- **一键更新**——管理员在网页或 Android 设置里按「从 GitHub 安装更新」，服务器自行升级，无需在 VPS 上手写脚本。
- **网站安全**——Content-Security-Policy、带 HttpOnly/SameSite=Strict 的 cookie、Origin 校验，以及 HTTP 端口防开放重定向。
- **管理员限额与清理**——Belka 管理员可设置实例限额（消息长度、聊天消息数上限、频道、语音、群组）、开关每周自动清理，并可立即清空所有消息；Android 中同样可用。
- **双通话传输**——WebSocket 媒体中继（主用，Yggdrasil 也可用）与 WebRTC（点对点，管理员开启；SDP/ICE 经 `voice_signal`，失败自动回退中继）。
- **服务器自动更新**：VPS 与路由器每天检查 GitHub 并自动安装新版本；管理员会看到更新提醒，并可点击「立即检查 GitHub 更新」。

- **服务器、频道与私聊**——与 Discord 类似：文字频道、语音房、带权限的角色
  （`manage_server`、`manage_channels`、踢人/封禁等）、按昵称搜索好友、
  邀请链接。
- **端到端加密（E2E）**——消息在发送方设备上加密、在接收方设备上解密。
  服务器只存储密文。
- **一对一与群组通话**（最多 20 人）：语音、摄像头、带**声音**的屏幕共享，
  浏览器与 Android 之间双向可用。最小化标签页或锁屏都不会中断通话。
- **共同观看**（仅 Clearnet 构建）：YouTube、VK 视频和 Rutube 多人同步播放，
  由主播控制暂停与进度。
- **语音消息**最长 30 秒——仅限私聊；在接收方听完后会从服务器删除。
- **文件**——附件上传到文件托管 GoFile（无需注册），聊天中只出现
  链接卡片；陌生人发来的文件带有警告。
- **原生 Android 客户端**（[belka-android](https://github.com/checklist2012/belka-android)）——
  服务器会自动为它提供更新，无需手动重装。
- **更新日志**（「有什么新功能」）直接显示在界面中、按申请授予的徽章、赞助者徽章。
- **极简部署**：一个静态二进制 + 一个 SQLite 文件。
  没有 Redis、Postgres 和队列——廉价 VPS 即可运行。
- **省资源的服务器**：附件不存储在服务器上（只有链接）、语音消息听完即删、
  消息历史只保留最近 100 条——几乎没有能把磁盘撑满的东西。

## 2.59 新内容
- **通话更流畅且不增加流量：** 网页客户端以最高 30 帧/秒编码摄像头和屏幕共享，并使用自适应字节预算（摄像头 280 KB/s，屏幕 240 KB/s）：先降低 JPEG 质量，跳过多余帧，静态画面仍然不编码。
- **移除屏幕共享表情回应**（网页客户端和服务器 WebSocket 处理程序），聊天消息回应保留。
- **便捷的通话邀请：**“添加好友到通话”按钮现在也支持服务器语音频道和私聊/群组通话；用好友列表（与 Android 相同）替代手动输入昵称，网页、Android 和桌面端均可一键接受邀请。
- **Belka 工坊：** 新增 PC 客户端（Windows/macOS/Linux），链接到下载站 <https://checklist2012.github.io/belka-yggdrasil/>。
- **安全：** 语音消息音频 MIME 白名单和 sandbox CSP，更新分发时验证真实 APK SHA-256，登录用户名枚举防护（dummy Argon2），语音上传限速，GitHub 令牌文件权限 0600，新增安全响应头和 `badge_url` 校验。
- **性能：** 会话列表仅需两条 SQL 查询，事件通过 `Arc<str>` 广播避免逐订阅者字符串复制，优化 SQLite 索引和缓存。

- **用户搜索：** 可按昵称/姓名、表情头像（例如输入“панда”或“panda”找到 🐼）以及注册编号 `#1`、`#2`… 搜索；结果中会显示编号。
## 截图

<table>
  <tr>
    <td width="50%"><img src="docs/screenshots/web-login.png" alt="Belka 登录界面"><br><sub>登录窗口（网页界面）：只需要昵称和密码，不需要邮箱或手机号</sub></td>
    <td width="50%"><img src="docs/screenshots/web-chat.png" alt="Belka 聊天"><br><sub>端到端加密私聊——消息即时送达</sub></td>
  </tr>
  <tr>
    <td width="50%"><img src="docs/screenshots/web-call.png" alt="Belka 视频通话"><br><sub>通话界面：视频通话参会者画面、麦克风、摄像头、屏幕与音频共享</sub></td>
    <td width="50%"><img src="docs/screenshots/web-incoming.png" alt="Belka 来电"><br><sub>通话界面：来电一键接听；同一账号的其他设备会停止响铃</sub></td>
  </tr>
</table>

以上是真实构建的实时截图：两个用户、两个浏览器、一次真实通话。

## 工作原理

简短回答「WebSocket + WebRTC」基本正确，只有一处关于通话媒体的细节。

```
┌──────────────┐   HTTPS / REST    ┌────────────────────┐
│ 浏览器        │ ────────────────► │ Belka (Rust, axum) │──► SQLite (belka.db)
│ Android      │                   │                    │
│              │ ◄── WebSocket ─── │ 事件、在线状态、    │
└──────────────┘   (单条连接)      │ 信令、媒体中继      │
                                   └────────────────────┘
```

### 传输与事件：一条 WebSocket

登录后客户端建立**一条 WebSocket 连接**，所有实时内容都走这条连接：
新消息、在线状态、表情反应、通话信令、共同观看状态。普通 HTTPS REST 请求
只用于加载初始状态、发送消息、文件和语音消息。连接断开时客户端会自愈：
自动重连、补齐遗漏，甚至在您断线瞬间点了「接听」时恢复通话画面。

### 加密：ECDH + AES-GCM 的 E2E

- 注册时在设备上生成 **ECDH P-256** 身份密钥对。
- 密码经 **PBKDF2-SHA-256（600,000 次迭代）** 变为密钥并派生出 `login_secret`；
  服务器只保存它的 **Argon2id** 哈希。
- 私钥由密码派生的 AES-GCM-256 密钥包裹后加密存储在服务器上——没有密码，
  服务器无法读取它。
- 每个会话都有自己的密钥；消息在设备上以 AES-GCM-256 加密，新成员不会
  获得旧历史的密钥。

结果：服务器数据库或备份被窃取也不会泄露聊天内容。

### 通话：两种传输——WebSocket 中继与 WebRTC

通话媒体（麦克风、摄像头、屏幕共享、屏幕音频）默认以**二进制帧通过服务器
媒体中继、走同一条 WebSocket**：服务器分为音频通道（PCM 24 kHz）和视频通道
（JPEG 帧），分发给参会者，用 VAD 门限剪掉静音，并跳过未变化的屏幕帧。
这样在经典 WebRTC 无法穿透 NAT/防火墙的网络中也能稳定通话——包括
Yggdrasil 网状网络内部。

设置 `BELKA_MEDIA_TRANSPORT=webrtc` 后，客户端切换到经典的
**WebRTC 点对点**连接（仅在设置 `BELKA_ICE_SERVERS`/`BELKA_TURN_BIND` 时才提供 ICE 服务器；VPS 默认没有）。两种模式的信令都是 WebSocket。缺少 AudioWorklet 的
WebRTC 失败时客户端会留在 WebSocket 中继上。

### 共同观看（仅本构建）

服务器保存观看会话：视频链接、播放位置和暂停状态。主播暂停或拖动进度时，
事件通过 WebSocket 发给所有人，每个客户端同步移动自己的内嵌播放器
（YouTube / VK 视频 / Rutube）。视频流本身由客户端直接从平台拉取，
服务器不转发流量。

### 其他细节

- **身份验证**——JWT 存放在 `HttpOnly; SameSite=Strict; Secure` Cookie 中。
- **数据库**——SQLite，启动时自动迁移；数据（数据库、语音文件、APK 更新）
  都在同一个目录 `/var/lib/belka-clearnet/` 中。
- **附件**不经过服务器：客户端上传到 GoFile（连通性检查、
  上传进度），聊天中只出现链接卡片。
- **Android 更新**——服务器提供 `GET /updates/android` 并分发 APK；
  客户端登录时检查并提示更新。
- **实例列表**——`GET /instances.json`：服务器会添加自身，并每天从 GitHub
  同步公共列表（环境变量 `BELKA_INSTANCES_URL`）。

---

## 在 VPS 上安装——逐步说明

### 第 0 步：所需条件

- 一台 **x86_64** VPS 或专用服务器，Debian 11+ 或 Ubuntu 22.04+
  （已测试；任何现代 Debian/Ubuntu 均可）。
- **root SSH 访问权限**（`ssh root@服务器IP`）。
- **域名（可选）**。有域名时安装脚本会在 **443** 端口搭建 Caddy 并申请
  免费的 Let's Encrypt 证书。没有域名（或 DNS 还没就绪）时，安装脚本会用自带的
  `tlswrap` 把 Belka 装在 **8443**：证书由安装脚本自行针对本机 IP 生成，
  您只需在设备上信任其 CA 一次。
- 端口 **80/443**（域名模式）或 **8443**（IP 模式）空闲。其他端口不对外开放：
  Belka 本身只监听 `127.0.0.1:18743`，前面是 Caddy 或 tlswrap。

最低配置：1 核 CPU + 512 MB 内存足够小团队使用；通话对 CPU 占用极低，
服务器从不转码视频。

### 第 1 步：（仅域名模式）把域名解析到 VPS

如果选择 IP 模式（8443）或暂时没有域名，请跳过此步：安装脚本会自动选模式。

在注册商/服务商的 DNS 面板中为域名添加指向服务器 IP 的 A 记录。
然后在任意机器上确认解析已生效：

```sh
dig +short chat.example.org        # 应打印出您的 VPS IP
# 没有 dig 时： getent hosts chat.example.org 也可以
```

如果打印的不是该 IP 或为空——请等待 DNS 传播（通常几分钟，有时最长一小时）
后重试。如果 DNS 还没好，安装脚本不会报错退出：它会以 IP 模式装在 8443，
之后重新运行带域名的安装命令即可补上域名模式。

### 第 2 步：一条命令运行安装脚本

以 root 登录 VPS，执行以下三条命令之一（做的事相同，只是 HTTPS 模式不同）：

```sh
# A）带域名（Caddy 443 端口，Let's Encrypt 证书）：
curl -fsSL https://raw.githubusercontent.com/checklist2012/belka-clearnet/main/install.sh | sh -s -- chat.example.org

# B）直接用 IP（tlswrap 8443 端口，证书由安装脚本自行生成）：
curl -fsSL https://raw.githubusercontent.com/checklist2012/belka-clearnet/main/install.sh | sh

# C）即使系统自动探测到了域名，也强制 IP 模式：
export BELKA_MODE=ip
curl -fsSL https://raw.githubusercontent.com/checklist2012/belka-clearnet/main/install.sh | sh
```

说明：`curl -fsSL …` 从 GitHub 下载安装脚本；`| sh -s -- 域名` 把域名作为参数
传给脚本。不带域名时安装脚本会自行探测（主机 FQDN → 主 IP 的反向 DNS）；
探测到且 DNS 已指向 VPS 时用域名模式，否则用 8443 的 IP 模式。
脚本不提问、也不等待任何输入。

### 第 3 步：等待安装完成

它会全自动按顺序完成：

1. `apt-get update` 并安装 `curl`、`ca-certificates`，缺少时还有 `caddy` 和 `openssl`。
2. 从 GitHub 下载本仓库的最新发行版（Belka 二进制、systemd 单元、最新 Android APK）。
3. 创建 `belka-clearnet` 系统服务（独立用户，数据在 `/var/lib/belka-clearnet`）并启动。
4. HTTPS，按所选模式：
   - 域名：写入 Caddy 配置，在 443 获取 Let's Encrypt 证书并做 HTTP→HTTPS 跳转；
   - IP：为本机 IP/域名自签证书（`tlswrap -init-hosts …`），安装 **8443** 的 HTTPS 前端
     服务，并在 ufw 启用时自动放行端口。供设备信任的 CA 位于
     `/etc/belka-clearnet/tls/ca.crt`。
5. 生成**第一个管理员的密码代码**并写入 `/etc/belka-clearnet/env`
   （`BELKA_BOOTSTRAP_CODE`）——注册第一个账号时会用到。
6. 把 Android APK 放到 `/var/lib/belka-clearnet/updates/`，供服务器分发给客户端自更新。

通常需要 1–3 分钟。结束时安装脚本会打印站点地址。

### 第 4 步：注册第一个账号（管理员）

```sh
sudo cat /etc/belka-clearnet/env
```

找到 `BELKA_BOOTSTRAP_CODE=…` 一行——那就是您的代码（请保存好，它只显示在这里）。然后：

1. 在浏览器打开 `https://chat.example.org`（或 `https://IP:8443`）。
2. 输入昵称和密码，并把代码填入第三个字段（「第一个管理员代码」）。
3. 点击**「注册」**。第一个账号将成为管理员：可以管理角色、服务器，
   并审核徽章申请。

之后注册无需代码。完全不需要邮箱和手机号。

### 第 5 步：验证一切正常

```sh
systemctl status belka-clearnet --no-pager        # 服务 active (running)
curl -I https://chat.example.org                  # 域名模式：HTTP/2 200
curl -k -I https://服务器IP:8443                    # IP 模式：200（-k 表示尚未信任 CA）
curl -s https://chat.example.org/updates/android  # 返回 Android APK 版本的 JSON
```

如果网站打不开，查看 `journalctl -u belka-clearnet -f`（服务实时日志），
以及按模式查看 `journalctl -u caddy -f` 或 `journalctl -u belka-clearnet-tlswrap -f`。

### 第 6 步：安装 Android 客户端（可选）

在网站上点击**「工坊」**按钮（左栏中的锤子加铅笔图标），里面有 APK 下载按钮。
或直接访问：`https://chat.example.org/updates/android/belka.apk`。
客户端之后会从同一台服务器自动更新。

## 更新

使用第 2 步的同一条命令（可以完全不带域名——模式会自动判定，
已签发的证书与 Caddy 配置不会无故重建）：安装脚本下载最新发行版并替换二进制；
数据库与数据不受影响：

```sh
curl -fsSL https://raw.githubusercontent.com/checklist2012/belka-clearnet/main/install.sh | sh -s -- chat.example.org
```

指定具体版本（而非最新版）——在命令前 export：
`export BELKA_RELEASE=v2.54` 后执行同一命令（必须先 export，因为
`VAR=x curl … | sh` 只会把变量作用于 `curl`）。

## 从源码手动安装

如果需要自己的二进制（其他架构、分支、审计）：

```sh
# 1. 克隆仓库
git clone https://github.com/checklist2012/belka-clearnet.git
cd belka-clearnet

# 2. 安装 Rust（如果没有）——官方 rustup 安装器
curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y
export PATH="$HOME/.cargo/bin:$PATH"

# 3. 构建安装包（交叉编译所需的 zig 由脚本自行下载）
BELKA_APK_FILE=$HOME/belka.apk sh scripts/build-clearnet.sh
#    → dist/belka-clearnet-x86_64.tar.gz（二进制 + APK + install.sh + unit）
```

`BELKA_APK_FILE` 可选：不设时打包不含 APK，`/updates/android` 将为空，
直到 `updates/` 目录出现该文件。APK 旁边可以放 `android-latest.json`
（版本号与 SHA-256），脚本会自动带上。

然后解压并运行包内同样的安装脚本（域名参数欢迎但非必需——不带时它会
自行选择 8443 的 IP 模式）：

```sh
tar -xzf dist/belka-clearnet-x86_64.tar.gz
cd belka-clearnet-ubuntu24-x86_64
sudo sh install.sh chat.example.org     # 或者直接： sudo sh install.sh
```

后续步骤（管理员代码、注册、检查）与上面第 4–6 步相同。

GitHub 发布版由 `.github/workflows/build.yml` 在 `v*` 标签时构建
（runner 上装 Rust + Zig，APK 从 `belka-android` 仓库拉取）。

## 配置

服务：`deploy/belka-clearnet.service`（DynamicUser、StateDirectory）；
IP 模式前端：`deploy/belka-clearnet-tlswrap.service`。

| 环境变量 | 设置位置 | 默认值 |
|---|---|---|
| `BELKA_ADDR` | unit | `127.0.0.1:18743`（在 Caddy/tlswrap 之后） |
| `BELKA_DATA_DIR` | unit | `/var/lib/belka-clearnet` |
| `BELKA_SECURE_COOKIE` | unit | `1` |
| `BELKA_ICE_SERVERS` | unit | `[]`（WebRTC 模式的 STUN/TURN JSON 数组） |
| `BELKA_MEDIA_TRANSPORT` | 服务环境变量 | `websocket`（或 `webrtc`） |
| `BELKA_BOOTSTRAP_CODE` | `/etc/belka-clearnet/env` | 安装时生成 |
| `BELKA_MODE`（安装时） | 安装脚本环境变量 | `auto`（`domain`=Caddy:443，`ip`=tlswrap:8443） |
| `BELKA_ANDROID_APK` / `BELKA_UPDATE_DIR` | 服务环境变量 | APK 搜索：这些路径 → `<data>/updates/belka.apk` → `/mnt/flash/belka.apk` |

数据：`/var/lib/belka-clearnet/`（数据库 `belka.db`、`jwt.secret`、`voice/` 语音文件、`updates/` APK）。

对外端口：80/443（Caddy）或 8443（tlswrap）。Belka 本身只监听 loopback。

## Clearnet 与 Ygg 构建有何不同

- `watch` 功能**启用**：共同观看只在此构建中存在。
- 公共 HTTPS：按域名用 Caddy + Let's Encrypt 走 443，或按 IP 用自带 `tlswrap`
  走 8443 并自动生成证书——由安装脚本决定（环境变量 `BELKA_MODE`），
  两种模式的 Cookie 都是 secure。

面向无公网 IP 的家用路由器 Ygg 版本在仓库
[belka-yggdrasil](https://github.com/checklist2012/belka-yggdrasil)，
Android 客户端在
[belka-android](https://github.com/checklist2012/belka-android)。

## 实例：如何把自己的服务器加入选择列表

服务器已经在 `GET /instances.json` 中提供自身。额外服务器有三种加法（完整指南在 belka-android 仓库）：
在自己仓库根目录的 `instances.json` 里加一行（Clearnet——belka-clearnet；Ygg——belka-yggdrasil；所有客户端可见，服务器启动时和每天同步）；或写进服务器数据目录的 `instances.json`（VPS：`/var/lib/belka-clearnet/`；路由器：`/etc/belka/data/`；首次启动自动创建，与 GitHub 列表合并，文件变化会自动使缓存失效，无需重启）；或在手机上手动添加。格式：`{"name": "...", "url": "https://..."}`；Ygg 用 `https://[IPv6]:8443`（方括号）。

## 仓库地图（供 AI 助手）

- `belka-0.1.0/src/main.rs`——服务器：认证、消息（E2E）、通话/信令、
  语音消息、更新日志、`/updates/android*`。
- `belka-0.1.0/src/build.rs` + `web.rs`——静态资源的内嵌/分发。
- `belka-0.1.0/src/calls.rs`——通话状态（响铃/进行中，60 秒宽限）。
- `belka-0.1.0/src/voice_media.rs`——通话的二进制 WebSocket 媒体中继。
- `belka-0.1.0/src/watch.rs`——共同观看（仅 Clearnet 构建）。
- `belka-0.1.0/static/`——网页客户端（`app.js`、`voice-ui.js`、`voice-media.js`、
  `crypto.js`、`watch.js`、`ui.js`、`sounds.js`、`directory.js`、`console.js`）。
- `deploy/install.sh`——把安装包装入系统（Caddy/tlswrap、systemd、env）。
- `deploy/belka-clearnet.service`——服务器单元；`deploy/belka-clearnet-tlswrap.service`
  ——8443 HTTPS 前端单元（IP 模式）。
- `tlswrap/`——带自签 CA 的 HTTPS 前端工具（与路由器上同一个 crate）。
- `scripts/build-clearnet.sh`——从源码构建安装包（CI 使用）。
- `install.sh`——在空白 VPS 上的一键部署脚本。
- `docs/screenshots/`——本 README 的界面截图。

## 诊断

`systemctl status belka-clearnet`、`journalctl -u belka-clearnet -f`、
`curl https://<域名>/updates/android`。

## 支持 Belka 开发者

如果 Belka 对你有帮助，可以直接支持项目的创建者和开发者（这不是实例赞助者徽章——那个由你的服务器所有者设置）：

- BTC：`bc1qtt67fvj2r8g9u60dxnlvp9q7h4r4cctl0ar7vp`
- ETH：`0x09a404df79d3521e6a317d8a455416e442b0a8a9`
- USDT（TRC-20）：`TBz6d1yGetZfkA9a4C1KphKYtTTjnTS5Zx`

## 许可证

MIT——见仓库根目录的 `LICENSE` 文件。


---

### 传输现状（修正旧文档）

Belka 有**两种可用的通话传输**，而不是「WebSocket 加一个实验开关」：

1. **WebSocket 中继**——主路径。`/ws` 负责消息事件与信令；媒体走独立的 `/voice-media/{id}` WebSocket，二进制帧为 8 字节目标 id + 1 字节类型 + 12 字节 IV + AES-GCM。服务端拆分音频（0/3）与视频（1/2），VAD 剪静音，丢弃过期帧，不缓存。Yggdrasil 下无需端口映射即可工作。
2. **WebRTC**——第二路径，管理员通过 `media_transport = webrtc`（env `BELKA_MEDIA_TRANSPORT`）开启。SDP/ICE 放在 `voice_signal.signal.rtc` 中。`/rtc-config` 下发 ICE 服务器。Android 上 WebRTC 只接收（`caps{send:false,recv:true}`），麦克风始终走中继以免双重声音。WebRTC 失败时留在中继。

两种模式的信令都是 `/ws`；媒体**不在同一个 WebSocket 上**。
