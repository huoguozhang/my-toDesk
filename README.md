# my-toDesk

类 ToDesk 的远程桌面控制系统。画面走 WebRTC（P2P 直连），控制指令走 DataChannel（P2P），信令走服务端 WebSocket。媒体流不经过服务端，服务端只负责让两端"互相找到对方"并完成连接建立。

## 支持平台与能力

| 连接方向 | 能力 |
|----------|------|
| Mac ↔ Mac | 全控制（屏幕共享 + 键鼠注入） |
| Windows → Mac | 全控制 |
| iOS → Mac | 全控制 |
| Mac → iOS | 仅投屏 / 远程摄像头（iOS 系统限制） |

## 核心功能

### 远程连接与控制

- P2P 屏幕共享：基于 WebRTC MediaStream，画面不经过服务端
- 键鼠注入：通过 DataChannel 传输控制指令，被控端调用系统 API（macOS CGEvent）注入键鼠事件
- 文本直输：支持远程直接输入文本（适配 iOS 软键盘场景）
- 低延迟控制：紧凑 JSON 指令格式，减少传输体积

### 输入映射

- 触控模式（Touch Mode）：单指点击=左键点击，长按 500ms=右键，单指拖拽=滚轮滚动
- 指针模式（Pointer Mode）：单指拖拽=移动远程光标，单指点击=左键点击
- 坐标归一化：触控坐标经逆矩阵变换后归一化为 0~1，与被控端分辨率解耦
- 虚拟键盘面板：底部滑出面板提供 F1~F12 功能键、Ctrl/Alt/Shift/Meta 修饰键（支持锁定态）、常用组合键快捷按钮
- 修饰键持续态：修饰键 toggle 锁定，普通键按下后自动释放

### 平移缩放

- 双指缩放：缩放范围 1.0x ~ 4.0x，超出范围自动 clamp
- 双指平移：以双指焦点为中心平移画面，自动限制边界防止越界
- 坐标逆变换：缩放/平移后的触控坐标正确映射回远程桌面实际坐标
- 一键复位：缩放比 > 1.05 时显示复位按钮，点击恢复原始视图

### 安全防护

#### 三开关验证模型

设备安全采用三个独立开关，可任意组合：

- 临时密码：6 位随机密码，30 分钟自动过期并刷新，支持手动刷新
- 长期密码：用户自定义密码，持久有效
- 授权连接：被控端弹窗确认，用户可选择允许/拒绝/拉黑

#### 连接验证流程

1. 黑名单前置检查 → 命中直接拒绝
2. 全开关关闭 → 拒绝（返回 no_method）
3. 密码校验（临时或长期任一匹配即通过）
4. 密码不通过但开了授权连接 → 被控端弹窗确认（返回 need_confirm + requestId）
5. 仅密码不过 → 拒绝（返回 wrong_password）

#### 防暴力破解

- 临时密码定时轮转：30 分钟自动过期，攻击者无法长时间尝试同一密码
- 手动刷新：用户可随时强制刷新临时密码，立即使旧密码失效
- 授权连接兜底：即使密码泄露，开启授权连接后仍需被控端手动确认

#### 黑名单机制

- 按用户拉黑：基于用户 ID，该用户所有设备均无法连接
- 按设备拉黑：基于设备码，精确屏蔽单台设备
- 即时生效：黑名单检查在验证流程最前置，命中即拒绝
- 授权弹窗拉黑：被控端收到连接请求时可一键选择"拒绝并拉黑"
- 黑名单管理：支持查看列表、移除解禁

## 技术架构

### 整体架构图

```
┌─────────────────────────────────────────────────────────────────────┐
│                          用户设备层                                    │
├──────────────┬──────────────┬──────────────┬───────────────────────-─┤
│  mApp        │  deskApp     │  mWeb        │  deskWeb    │  fe       │
│  手机端 App   │  桌面端 App  │  手机端 H5    │  桌面端 H5  │  后台管理  │
│  Flutter     │  Flutter     │  React+Umi   │  React+Umi  │  React+Umi│
│  iOS/Android │  macOS/Win   │  antd-mobile │  antd       │  antd     │
└──────┬───────┴──────┬───────┴──────┬───────┴──────┬──────┴────┬──────┘
       │              │              │              │           │
       │   WebView 加载 mWeb         │   WebView 加载 deskWeb   │
       │              │              │              │           │
       └──────────────┴──────────────┴──────────────┴───────────┘
                                     │
                          HTTP REST + WebSocket
                                     │
                                     ▼
                    ┌─────────────────────────────────┐
                    │          Server (Go)             │
                    │        GoFrame v2 框架            │
                    │                                  │
                    │  ┌───────────┐  ┌────────────┐  │
                    │  │  信令转发   │  │  设备管理   │  │
                    │  │  (WebSocket)│  │  鉴权/会话  │  │
                    │  └───────────┘  └────────────┘  │
                    └─────────┬───────────────┬───────┘
                              │               │
                    ┌─────────┴──┐    ┌───────┴──────┐
                    │   MySQL     │    │    Redis     │
                    │  用户/设备   │    │  Token/会话  │
                    └────────────┘    └──────────────┘
```

### WebRTC 信令流程

```
被控端(deskApp) ──ws注册──► Server ◄──ws注册── 控制端(mApp)
                                │
控制端 输入连接码 ─────────────►│─────► 通知被控端
控制端 offer(SDP) ─────────────►│─────► 被控端
被控端 answer(SDP) ────────────►│─────► 控制端
双方 ICE candidate ────────────►│─────► 互相转发 (Trickle ICE)
                                │
          建连成功 → P2P 直连，Server 退出该会话
          画面: WebRTC MediaStream
          控制: WebRTC DataChannel（键鼠/触摸指令）
```

### 客户端架构

采用 **Flutter 壳 + WebView 内容** 方案：
- Flutter 壳：负责系统级能力（屏幕采集、键鼠注入、WebRTC 媒体、权限管理）
- WebView 内容：承载频繁更新的业务界面（H5 页面），实现热更新

Flutter 端内部架构：
- 状态管理：Provider + ChangeNotifier (MVVM)
- 网络请求：Dio + Token 拦截器
- 平台策略模式：`platform/interfaces/` (抽象) → `platform/macos/` / `platform/ios/` / `platform/windows/` (实现)

### 技术选型一览

| 层级 | 技术 | 用途 |
|------|------|------|
| 服务端框架 | GoFrame v2 | HTTP/WebSocket/ORM/配置管理 |
| 数据库 | MySQL | 用户、设备、安全设置持久化 |
| 缓存 | Redis | Token 存储、会话状态 |
| 客户端框架 | Flutter 3.19+ | 跨平台原生壳 |
| 实时通信 | WebRTC | P2P 音视频/屏幕流 + DataChannel 控制 |
| 信令通道 | WebSocket | SDP/ICE 交换 |
| Web 框架 | UmiJS 4 + React 18 | H5 页面 |
| 手机端 UI | antd-mobile 5 | 移动端组件库 |
| 桌面端/后台 UI | Ant Design 6 | 桌面端组件库 |
| 状态管理(Web) | MobX | 响应式状态 |
| 包管理(Web) | pnpm | 依赖管理 |

## 目录结构

```
my-toDesk/
├── server/        # 服务端 (Go + GoFrame v2)
├── mApp/          # 手机端 Flutter 壳
├── mWeb/          # 手机端 H5 (Umi + antd-mobile)
├── deskApp/       # 桌面端 Flutter 壳
├── deskWeb/       # 桌面端 H5 (Umi + React)
├── fe/            # 后台管理系统 (Umi + Antd)
├── packages/      # 共享包 (如 logger)
└── docs/          # 文档
```

### 端口分配

| 服务 | 端口 |
|------|------|
| server | 8066 |
| mWeb | 8077 |
| deskWeb | 8088 |
| fe (后台管理) | 800 |

### 接口前缀

| 端 | 前缀 |
|----|------|
| 手机端 App | `/m-app/` |
| 桌面端 App | `/d-app/` |
| 手机端 Web | `/m-web/` |
| 桌面端 Web | `/d-web/` |
| 后台管理 | `/fe/` |

## 本地开发

### 前置依赖

| 依赖 | 版本要求 | 用途 |
|------|---------|------|
| Go | >= 1.23 | 服务端编译运行 |
| GoFrame CLI (gf) | latest | 服务端热更新/代码生成 |
| MySQL | 8.x | 数据持久化 |
| Redis | >= 6.x | Token/会话缓存 |
| Flutter SDK | >= 3.19.0 | 客户端编译 |
| Node.js | >= 18 | Web 端开发 |
| pnpm | latest | Web 端包管理 |

### 1. 启动服务端

```bash
# 进入 server 目录
cd server

# 安装 GoFrame CLI（如未安装）
go install github.com/gogf/gf/cmd/gf/v2@latest

# 创建 .env 文件，填入实际数据库配置
cat > .env << 'EOF'
DB_HOST=xxx
DB_PORT=xxx
DB_USER=xxx
DB_PASS=xxx
DB_NAME=xxx
EOF

# 确保 MySQL 中已创建对应数据库
mysql -u <user> -p -e "CREATE DATABASE IF NOT EXISTS todesk DEFAULT CHARSET utf8mb4;"

# 确保 Redis 运行中
redis-cli ping  # 应返回 PONG

# 启动服务（支持热更新，代码修改后自动重启）
gf run main.go
```

服务启动后：
- API 地址：http://localhost:8066
- Swagger 文档：http://localhost:8066/swagger

### 2. 启动 Web 端

```bash
# 手机端 H5
cd mWeb
pnpm install
pnpm dev        # 启动在 :8077

# 桌面端 H5
cd deskWeb
pnpm install
pnpm dev        # 启动在 :8088

# 后台管理
cd fe
pnpm install
pnpm dev        # 启动在 :800
```

### 3. 启动 Flutter 客户端

```bash
# 桌面端 (macOS)
cd deskApp
flutter pub get
flutter run -d macos

# 手机端 (iOS 模拟器)
cd mApp
flutter pub get
flutter run -d ios
```

### 快速启动（全部服务）

```bash
# 终端 1: 服务端
cd server && gf run main.go

# 终端 2: 手机端 H5
cd mWeb && pnpm dev

# 终端 3: 桌面端 H5
cd deskWeb && pnpm dev

# 终端 4: 后台管理
cd fe && pnpm dev

# 终端 5: 桌面端 Flutter
cd deskApp && flutter run -d macos
```
