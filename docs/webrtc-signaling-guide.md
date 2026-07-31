# 远程桌面 WebRTC + 信令服务器 · 系统学习指南

> 面向 my-toDesk 项目的学习文档。目标：从零建立对"远程桌面为什么能连上、数据怎么流动"的完整认知，并能动手写出信令服务器。
>
> **阅读方式**：按 L0 → L1 → L2 → L3 循序渐进。L0 是写信令 server 的最小必备，看完即可开工；后面几层是理解"为什么"和走向生产。每节结构统一：**直觉类比 → 原理 → 在本项目的位置 → 易错点**。

---

## 学习路线总览

| 层级 | 主题 | 学完能做什么 | 优先级 |
|------|------|------------|--------|
| **L0** | 信令服务器最小必备 | 动手写单机内存版信令 server | ⭐ 现在必学 |
| **L1** | WebRTC 全景（SDP/NAT/STUN/TURN/ICE） | 理解整条链路为什么这么设计 | 紧接着学 |
| **L2** | 客户端接入（flutter_webrtc / 分层架构） | 看懂并改 mApp 代码 | 信令通后 |
| **L3** | 生产进阶（coturn/鉴权/Redis/媒体质量） | 上线与水平扩展 | 要部署时 |

---

## 第 0 章 用"打电话"理解整个系统（全局直觉）

远程桌面要解决的核心问题：**手机(mApp) 怎么看到并控制远处的一台 Mac(deskApp)？**

把它想象成两个人打电话：

1. **交换电话号码**——两个人得先知道怎么找到对方。但他们不认识，需要一个**通讯录中介**帮忙互相报号码。→ 这就是**信令服务器（server）**干的事。
2. **真正通话**——号码交换完，两个人**直接通话**，中介挂断、不再参与。→ 这就是 **WebRTC P2P**：视频画面、控制指令都在两端**直连**，不经过 server。
3. **穿墙问题**——两个人都在各自公司的内网里（有前台/总机），外面打不进来。需要技巧才能建立直连。→ 这就是 **NAT 穿透（STUN/TURN/ICE）**。

记住这三句话，整份文档都是在展开它们：

> **信令负责"交换名片"，WebRTC 负责"直连传输"，STUN/TURN/ICE 负责"打通内网到内网的路"。**

本项目三条通道对应关系：

```
              ┌── 信令通道（WebSocket，经 server）：只在建连时交换名片
mApp ─────────┼── 媒体通道（WebRTC，P2P 直连）：被控端屏幕画面
              └── 控制通道（DataChannel，P2P 直连）：键鼠/触控指令
```

---

# 第一部分 · L0：信令服务器最小必备 ⭐

这一部分学完，你就能写单机内存版信令 server。**这里完全不需要懂 SDP/ICE 的内部细节**——server 只是把它们当作"名片文本"原样转发。

## 1.1 信令服务器到底干什么

### 直觉
就是第 0 章的"通讯录中介"。两端要建立 P2P，必须先交换一些**建连信息**（我支持什么编码、我的候选网络地址是什么），但它们**素未谋面、无法直接联系**，所以需要一个双方都能访问的公共服务器帮忙转发这些信息。

### 原理
- 信令**没有标准协议**——WebRTC 规范故意不规定信令怎么传，你可以用 WebSocket、HTTP、甚至短信。工程上最常用 **WebSocket**（全双工、实时）。
- server 转发的三类消息：
  - **offer / answer**：媒体能力协商（SDP 文本）
  - **candidate**：网络候选地址（ICE candidate）
  - **bye**：挂断
- **关键认知：server 不理解也不需要理解这些消息内容**，只按 `sessionId` 把 A 的消息丢给 B。它是个"透明中转"。

### 在本项目的位置
- `server/internal/logic/room`（房间管理与转发）
- `server/internal/controller/signaling`（ws 端点）
- 客户端对应 `mApp/lib/platform/interfaces/signaling_service.dart` 的 `SignalMessage`

### 易错点
- ❌ 以为"画面/控制也经过 server" → 不。server 只管建连阶段，连通后完全不参与，否则失去 P2P 低延迟的意义。
- ❌ 想让 server 去"解析 SDP" → 没必要，透传即可。

## 1.2 Offer / Answer 协商模型

### 直觉
两个人见面前先互报条件："我会说中文和英文"（offer）→ 对方回"那我们用中文"（answer）。这叫**协商**：谈拢一套双方都支持的媒体参数。

### 原理
WebRTC 用一问一答确定连接参数，角色固定：
- **发起方（Caller）**：`createOffer()` → `setLocalDescription(offer)` → 把 offer 发给对方。
- **应答方（Callee）**：收到 offer → `setRemoteDescription(offer)` → `createAnswer()` → `setLocalDescription(answer)` → 把 answer 发回。
- 发起方收到 answer → `setRemoteDescription(answer)`。协商完成。

一句口诀：**本地的叫 Local，对端的叫 Remote；自己生成的先 setLocal，收到的先 setRemote。**

```
Caller(主控 mApp)                     Callee(被控 deskApp)
  createOffer                              │
  setLocalDescription(offer)               │
  ──────────── offer ─────────────────────►│ setRemoteDescription(offer)
                                           │ createAnswer
                                           │ setLocalDescription(answer)
  setRemoteDescription(answer)◄── answer ──┤
  ✅ 协商完成，进入 ICE 连通检查
```

### 在本项目的位置
- 主控 = mApp（生成 offer）；被控 = deskApp（生成 answer）。
- server 只转发这两条消息，不生成、不修改。

### 易错点
- ❌ 顺序错：还没 setRemoteDescription 就 createAnswer → 报错。
- ❌ 双方都想当 Caller（"glare"冲突）→ 本项目由"谁发起连接谁当 Caller"避免，天然无冲突。

## 1.3 房间模型（Room）

### 直觉
中介的桌上有很多份"正在进行的介绍"，得用一个编号把"张三↔李四"这一对归到一起，别把张三的名片发给了王五。这个编号就是 **sessionId**。

### 原理
- server 维护一张表：`sessionId → Room`。
- 每个 Room 有两个"槽位"：`initiator`（主控）和 `responder`（被控），各存一条 ws 连接。
- 转发逻辑极简：**收到某端的消息 → 找到同房间的另一端 → 发过去**（"发给对端"= peer relay）。
- **pending 缓存**：两端 ws 不一定同时到。先到的一方发的 offer/candidate 先暂存进 `pending[]`，等对端 ws 连上立即按序投递，避免早到的消息丢失。

```
Room(sessionId = "sess-123")
 ├─ initiator : ws-conn(mApp)
 ├─ responder : ws-conn(deskApp)
 └─ pending[] : 对端未就绪时暂存的消息
```

### 在本项目的位置
`logic/room`：建房、加入、按对端转发、断开清理。

### 易错点
- ❌ 忘记清理：一端断开没删 Room → 内存泄漏 + "幽灵房间"。要监听 ws 关闭事件做清理。
- ❌ 没处理"消息早到" → 偶发连不上，且难复现。pending 缓存就是为它。

## 1.4 WebSocket 基础

### 直觉
HTTP 像"寄信"——你问一句、服务器答一句，答完连接就断。WebSocket 像"打电话不挂"——建立一次后，双方**随时都能主动说话**，直到有人挂断。信令需要 server 主动推送（比如把对端的 answer 推给你），所以用 WebSocket 而不是 HTTP。

### 原理
- **建立**：客户端发起 HTTP 请求带 `Upgrade: websocket` 头，服务器同意后"升级"为 ws 长连接。
- **三个生命周期事件**：`onOpen`（连上）、`onMessage`（收到消息）、`onClose`（断开）。收发都是**帧（frame）**，可传文本或二进制。
- **心跳**：长连接可能被中间设备静默掐断，用 ping/pong 保活 + 检测掉线。

### 在本项目的位置
- server：GoFrame 里 `r.WebSocket()` 拿到连接，循环 `ReadMessage / WriteMessage`。
- 注意：ws 端点**不要**放进带 `MiddlewareHandlerResponse` 的路由组（那个会把响应包成 JSON，和 ws 协议冲突），要用 `s.BindHandler` 单独注册。
- 客户端：`web_socket_channel` 包。

### 易错点
- ❌ 用 HTTP 轮询模拟实时推送 → 延迟高、浪费。信令天生该用 ws。
- ❌ 并发写同一个 ws 连接 → ws 库通常不允许并发写，需要串行化（加锁或用单独的发送 goroutine）。

## 1.5 Go 并发安全（写 server 的地基）

### 直觉
房间表是一张所有连接都在同时读写的"公共白板"。如果两个人同时往同一格子写字，字就花了（数据竞争）。需要"谁写谁先举手锁住"。

### 原理
- **goroutine**：Go 的轻量线程，每条 ws 连接通常配一个 goroutine 循环读消息 → 天然并发。
- **数据竞争**：多个 goroutine 同时读写同一个普通 `map` 会直接 panic（Go 会检测到 "concurrent map writes"）。
- **两种解法**：
  - `sync.RWMutex`：读多写少时，读加 `RLock`、写加 `Lock`。
  - 并发安全容器：GoFrame 的 `gmap`（内部已加锁）。
- **channel**：goroutine 之间传递消息的管道，"用通信代替共享内存"。发送 goroutine 模式常用它串行化 ws 写。

### 在本项目的位置
- 房间表 `map[string]*Room` + `sync.RWMutex`，或直接 `gmap.StrAnyMap`。
- 每个 Room 内的两条连接读写也要保护。

### 易错点
- ❌ 忘加锁 → 线上偶发 panic，压测才暴露。
- ❌ 锁粒度太大（全局大锁）→ 性能瓶颈。通常"房间表用一把锁，单房间内再用小锁"。
- ✅ 学习技巧：写代码时加 `go run -race` 开启竞争检测器，能自动抓出数据竞争。

---

# 第二部分 · L1：WebRTC 全景

信令写完后，你会想知道那些"名片文本"里到底是什么、两端怎么真的连上的。这一部分补齐。**难点集中在 NAT/STUN/TURN/ICE**，是远程桌面能否连上的命根子。

## 2.1 SDP（会话描述协议）

### 直觉
offer/answer 里那坨长文本就是 SDP，相当于一张**详细的技术名片**：我支持哪些视频编码（H264/VP8）、音频编码、我的网络候选地址、加密指纹等。

### 原理
- SDP 是纯文本，一行行 `key=value`（如 `m=video ...` 描述媒体行，`a=...` 是属性）。
- 你**基本不需要手写或手改** SDP，`createOffer/createAnswer` 会自动生成。只需会大致看懂 media 行和 codec。
- 高级场景（强制某编码、改带宽）才会去"改 SDP"，初学不用碰。

### 在本项目的位置
作为 `SignalMessage.sdp` 字符串被 server 透传。server 不解析。

### 易错点
- ❌ 一上来就深啃 SDP 每个字段 → 性价比低。**会看不用会写**即可。

## 2.2 NAT（为什么内网互相连不上）

### 直觉
你家路由器 / 公司网络就是一个"总机"。内网的很多设备共用一个公网 IP，靠"分机号"（端口）区分。外部只知道总机号码，不知道该转给哪个分机，所以**外面无法主动打进来**。

### 原理
- NAT（网络地址转换）把"内网 IP:端口"映射成"公网 IP:端口"。
- 内网设备主动往外发包时，NAT 临时开一个"洞"（映射），回包能原路返回；但外部**主动**发起的包，NAT 不知道转给谁，直接丢弃。
- 两台设备都在各自 NAT 后面 → 谁都无法主动连对方 = 远程桌面的核心难题。
- NAT 有不同"严格程度"（全锥形 / 端口限制 / 对称型），越严格越难穿透，对称型往往只能靠 TURN 中继。

### 在本项目的位置
mApp 在运营商 NAT + 家庭/公司路由后，Mac 也在自己网络后 → 必须靠下面的 STUN/TURN/ICE。

### 易错点
- ❌ 本机 localhost 测试一切正常，上真机跨网络就连不上 → 就是 NAT 在作怪，别忽略真实网络测试。

## 2.3 STUN（问"我的公网地址是什么"）

### 直觉
你在公司内网，不知道自己在外界看起来是什么号码。于是打给一个外部朋友（STUN 服务器）问："你看到我的来电号码是多少？"朋友告诉你 → 你就知道了自己的公网地址，可以把它写进名片给对方。

### 原理
- STUN 服务器做一件事：把它**看到的你的公网 IP:端口**回告给你。
- 拿到后，两端交换各自的公网地址，尝试**直接打洞连接**（双方几乎同时向对方公网地址发包，把 NAT 的洞撑开）。
- STUN 很轻量、免费公共服务器很多（如 Google 的 stun 服务器），**大部分家用网络靠 STUN 就能直连**。

### 在本项目的位置
`session/create` 下发的 `iceServers` 里包含 STUN 地址。

### 易错点
- ❌ 以为有 STUN 就 100% 能连 → 对称型 NAT 下 STUN 失效，需要 TURN 兜底。

## 2.4 TURN（打洞失败时的中继兜底）

### 直觉
如果两个内网实在打不通洞（NAT 太严），就找一个**双方都能访问的公网服务器当"二传手"**：我把数据发给它，它转给对方。牺牲一点延迟，但保证连得上。

### 原理
- TURN 是 STUN 的扩展：不仅告诉你公网地址，还能**替你中转所有媒体数据**。
- 代价：数据绕经服务器，**消耗服务器带宽**（贵），延迟增加，所以只在直连失败时才用。
- 需要鉴权（不能让人白嫖你的带宽），本项目用 **coturn + 临时凭证**（见 L3）。

### 在本项目的位置
- `.env` 里的 `TURN_HOST/PORT/USER/PASSWORD`（coturn）。
- server 在 `session/create` 时算出**临时凭证**下发，不写死在客户端。

### 易错点
- ❌ 把 TURN 长期账号密码打包进 App → 被抓包盗用带宽。必须用短期临时凭证。
- ❌ 不部署 TURN → 严格网络下用户直接连不上，且难排查（"有人能连有人不能连"）。

## 2.5 ICE 与 Trickle ICE（把上面全串起来的框架）

### 直觉
ICE 是个"总调度"：它把"直连、STUN 打洞、TURN 中继"这几条可能的路**全都收集起来**，然后逐一测试，**挑一条能通且最优的**用。

### 原理
- **候选（candidate）**：每一条可能的通路就是一个 candidate。分三类：
  - `host`：本机内网地址（同一局域网直连）
  - `srflx`（server reflexive）：STUN 拿到的公网地址
  - `relay`：TURN 中继地址
- ICE 收集所有候选 → 两端交换 → **成对连通性检查** → 选出最佳可用对。优先级：host > srflx > relay（越直连越优先）。
- **Trickle ICE**：候选是**陆续、异步**产生的。不必等收集完再发，而是"产生一个就通过信令发一个"，边收集边检查，**大幅缩短建连时间**。
  - 这意味着信令 server 要支持**多次转发 candidate 消息**（不是一次性）。

### 在本项目的位置
- `SignalMessage(type: candidate)` 会被多次发送、多次转发。
- 客户端 `onIceCandidate` 回调里，每产生一个就通过 `SignalingService.send` 发出。

### 易错点
- ❌ 等 ICE 收集完才发 → 建连慢。用 trickle。
- ❌ server 只转发一次 candidate 就关通道 → 漏掉后续候选，连不上。

## 2.6 PeerConnection 与 DataChannel

### 直觉
- **PeerConnection**：两端之间那条"已经打通的隧道"总管，媒体（视频/音频）从这里流。
- **DataChannel**：在同一条隧道里额外开的一条"数据小道"，传任意数据——本项目用来传**键鼠/触控控制指令**。

### 原理
- `RTCPeerConnection` 是 WebRTC 的核心对象：管理协商、ICE、媒体轨道、连接状态。
- 关键回调：`onIceCandidate`（产生候选→发信令）、`ontrack`（收到对端媒体轨道→渲染）、`onConnectionState`（连接状态变化）。
- **DataChannel** 基于 SCTP，可配置**可靠有序**（像 TCP，适合控制指令，不能丢不能乱序）或不可靠（像 UDP，适合可丢的实时数据）。
- **重要**：DataChannel 应由 **Caller 在 createOffer 之前创建**，这样它会被写进 offer 的 SDP，连通后两端自动就绪。

### 在本项目的位置
- `mApp/lib/platform/interfaces/rtc_media_service.dart`：
  - `sendControl(event)` → `dataChannel.send(jsonEncode(event.toJson()))`
  - `buildRemoteVideoView()` → 由 `ontrack` 拿到的流渲染成 `RTCVideoView`
  - `connectionState` 流 ← `onConnectionState` 映射
- 控制指令用**归一化坐标(0~1)**，与被控端分辨率无关（见 `ControlEvent`）。

### 易错点
- ❌ 连通后才建 DataChannel → 可能错过协商，双方状态不一致。offer 前建。
- ❌ 控制指令用绝对像素坐标 → 换分辨率就错位。用归一化坐标。

## 2.7 完整建连时序（融会贯通）

把 L0+L1 串成一张图：

```
mApp(主控/Caller)          server(信令)           deskApp(被控/Callee)
  │  session/create ─────────►│ 建 Room, 下发 iceServers(STUN+临时TURN)
  │  ws connect(sessionId) ──►│◄── ws connect(sessionId)
  │                           │ (两端入房)
  │  建 DataChannel            │
  │  createOffer/setLocal      │
  │  ──── offer ──────────────►│──── 转发 ────►│ setRemote/createAnswer/setLocal
  │  setRemote ◄── answer ─────│◄─── 转发 ─────│
  │                           │               │
  │  onIceCandidate(多次)      │               │ onIceCandidate(多次)
  │  ──candidate──►转发──────►│──────────────►│ addIceCandidate
  │  addIceCandidate◄─转发◄───│◄──────────────│ ──candidate──►
  │                           │               │
  │  === ICE 连通检查, 选路 ===                 │
  │  onConnectionState=connected               │
  │  ┌─ ontrack: 远端画面 → 渲染                │
  │  └─ DataChannel open → sendControl 键鼠     │
  │  ═══════ P2P 直连, server 退场 ═══════      │
```

---

# 第三部分 · L2：客户端接入

## 3.1 flutter_webrtc

### 要点
- 它是 WebRTC 在 Flutter 的官方社区绑定，把上面的 `RTCPeerConnection / MediaStream / RTCDataChannel / RTCVideoRenderer` 暴露成 Dart API。
- 核心调用与 L1 完全对应：`createPeerConnection(config)` → `createDataChannel` → `createOffer` → `setLocalDescription` → 监听 `onIceCandidate/onTrack/onConnectionState`。
- 渲染：`RTCVideoRenderer` 初始化后把收到的流赋给 `renderer.srcObject`，用 `RTCVideoView(renderer)` 显示。

### 在本项目的位置
未来新增 `mApp/lib/platform/native/webrtc_media_service.dart` 实现 `RtcMediaService` 接口，DI 里把 `StubPlatformServices` 换成 `NativePlatformServices` 即可，**视图层零改动**。

## 3.2 Flutter 分层架构（mApp 已采用）

### 要点（MVVM + Repository + 平台抽象）
- **View（视图）**：只管布局和交互，逻辑委托给 ViewModel。
- **ViewModel**：`ChangeNotifier`，持有状态、响应用户操作，注入 Repository/UseCase。
- **Repository**：数据的单一来源，把 API 模型转成干净的领域模型。
- **平台抽象层**：把"系统能力（WebRTC/屏幕采集/键鼠注入）"抽象成接口，用桩/原生/WebView 多种实现替换。
- **核心价值 = 解耦**：换实现（桩→原生、假数据→真接口）只改 DI 一处，其它层不动。

### 在本项目的位置
```
mApp/lib/
├── platform/   ← 系统能力抽象 + 桩实现（与操作系统/平台隔离）
├── domain/     ← 领域模型 + 仓库接口 + 用例
├── data/       ← API 客户端 + 仓库实现
├── ui/features ← 各页面 view + view_model
└── core/       ← 配置/主题/常量/依赖注入
```

---

# 第四部分 · L3：生产与进阶

## 4.1 coturn 与临时凭证
- **coturn**：开源 STUN/TURN 服务器，自建以承载媒体中继。
- **临时凭证（REST API 约定）**：不下发长期密码，改用时限凭证：
  - `username = "{到期时间戳}:{deviceId}"`
  - `credential = base64(HMAC_SHA1(共享secret, username))`
  - coturn 侧配 `use-auth-secret` + 相同 `static-auth-secret`。
- server 在 `session/create` 时现算并随 `iceServers` 下发，过期自动失效。

## 4.2 鉴权与安全
- **连接码**：短期(如 5 分钟)、防爆破(错误计数 + 限流)。
- **session 归属校验**：ws 连接必须校验 `sessionId` + `token`，防止乱入他人房间。
- **升级路径**：轻量版(连接码+归属校验) → 用户登录 + JWT。
- 传输层：ws 用 `wss`（TLS），HTTP 用 `https`。

## 4.3 Redis 多实例与 Pub/Sub（何时接入）
- **触发点 = 单实例 → 多实例水平扩展**。多个 server 进程时，两端可能连到不同进程，A 进程内存里没有 B 的连接。
- **解法**：Redis Pub/Sub 跨实例转发——A `PUBLISH session:xxx`，持有对端连接的 B `SUBSCRIBE` 后从自己内存发出。
- Redis 还适合存：连接码(TTL)、设备在线注册表、session 元信息、防爆破计数器。
- **ws 连接对象永远在进程内存**，不进 Redis（无法序列化）。
- **在此之前单机内存版功能完全等价，且更快——不要提前引入。**

## 4.4 媒体质量（进阶）
- 带宽自适应、分辨率/帧率协商、拥塞控制（WebRTC 内建 GCC 算法）。
- 远程桌面偏好"清晰度优先"，游戏/视频偏好"流畅优先"，可按场景调 SDP/编码参数。

---

# 第五部分 · 动手练习（配合已装的 Go + Redis）

按顺序做，每步都要求"最小可运行"，做完就理解了对应知识点：

1. **Go 并发 map（对应 1.5）**：10 个 goroutine 同时写一个 `map` → 观察 panic → 加 `sync.Mutex` 修复 → 用 `go run -race` 验证无竞争。
2. **WebSocket 回声服务（对应 1.4）**：用 GoFrame 起一个 ws 端点，客户端发什么回什么，体会 open/message/close。
3. **信令转发雏形（对应 1.1~1.3）**：ws 服务维护房间表，把 A 的消息转发给同房间的 B——这就是信令 server 的核心。
4. **两个浏览器 tab 做 WebRTC 连接（对应 L1 全部）**：用上一步的信令，让两个 tab 建立 PeerConnection + DataChannel，互发文字。跑通即掌握整条链路。
5. **redis-cli 玩 Pub/Sub（对应 4.3）**：两个终端 `SUBSCRIBE ch` / `PUBLISH ch hi`，理解跨实例转发原理。

---

# 附录 A · 术语速查表

| 术语 | 一句话解释 |
|------|-----------|
| 信令(Signaling) | 建连阶段交换名片的过程，经 server 中转 |
| SDP | 描述媒体能力的文本名片 |
| Offer/Answer | 发起方问、应答方答的协商模型 |
| NAT | 内网↔公网地址转换，导致外部无法主动连内网 |
| STUN | 帮你查到自己的公网地址，尝试打洞直连 |
| TURN | 打洞失败时的公网中继服务器 |
| ICE | 收集所有候选路径并选最优的框架 |
| Candidate | 一条可能的连接通路(host/srflx/relay) |
| Trickle ICE | 边收集候选边发送，加速建连 |
| PeerConnection | 两端 P2P 连接的核心对象，媒体从这走 |
| DataChannel | P2P 上的任意数据通道，本项目传控制指令 |
| coturn | 开源 STUN/TURN 服务器实现 |

# 附录 B · 本项目代码映射

| 知识点 | server(Go) | mApp(Flutter) |
|--------|-----------|---------------|
| 信令消息 | `api/signaling` / `logic/room` | `platform/interfaces/signaling_service.dart` |
| 房间转发 | `logic/room` | — |
| ws 端点 | `controller/signaling` + `cmd.go` BindHandler | `WebSocketSignalingService`(待实现) |
| 会话/设备 | `controller/session` `controller/device` | `data/repositories/*` |
| WebRTC/DataChannel | 不参与(P2P) | `platform/interfaces/rtc_media_service.dart` |
| TURN 凭证 | `logic/turn` | `session/create` 返回的 iceServers |
| 分层解耦 | logic/service/controller | platform/domain/data/ui |

# 附录 C · 权威学习资料（建议检索关键词）

- **MDN WebRTC API**（最佳入门文档，搜 "MDN WebRTC API"）
- **webrtc.org** 官方站
- RFC 编号（需要精确定义时查）：
  - SDP：RFC 4566
  - STUN：RFC 5389 / 8489
  - TURN：RFC 5766 / 8656
  - ICE：RFC 8445
- **GoFrame v2 官方文档**：WebSocket、路由、并发容器 gmap
- **flutter_webrtc** pub.dev 与 GitHub 示例（example 目录是最好的教程）

---

> **下一步建议**：先过一遍 L0（半天），做练习 1~3；然后我们一起写 my-toDesk 的单机内存版信令 server，边写边对照本文档的 L0 章节，在真实代码里巩固。
