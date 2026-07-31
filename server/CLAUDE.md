# server — 服务端技术方案

## 定位

my-toDesk 的中枢服务端。**只做信令与协调，不碰媒体**。远程桌面画面走 WebRTC P2P（点对点直连），音视频/屏幕流不经过本服务；服务端只负责让两端“互相找到对方”并交换建立连接所需的信息。

## 技术栈
- go+goframe v2
- orm: dao 
- 存储 mysql redis


## 核心职责

1. **设备注册**：设备上线时注册，分配 / 校验连接码（类 ToDesk 9 位码）。
2. **在线状态**：维护设备在线列表与心跳。
3. **鉴权**：连接码 / 密码校验，防止乱连。
4. **会话管理**：控制端与被控端配对，维护房间关系。
5. **信令转发**：中转 SDP（offer/answer）与 ICE candidate。连接建立后服务端退场。

## 接口前缀（按端划分，互不混用）

| 端 | 前缀 |
|------|------|
| 桌面端 App | `/d-app/` |
| 桌面端 Web | `/d-web/` |
| 手机端 App | `/m-app/` |
| 手机端 Web | `/m-web/` |

- 信令 WebSocket 端点独立，如 `/signaling`（各端共用，靠握手参数区分角色）。
- REST 接口（登录、设备列表等）按上述前缀用 GoFrame group 路由分组。

## 信令流程（WebRTC 建连）

```
被控端 ──ws注册──► [server] ◄──ws注册── 控制端
控制端 输入连接码 ─► server ─► 通知被控端“有人要连你”
控制端 offer(SDP) ─► server ─► 被控端
被控端 answer(SDP) ─► server ─► 控制端
双方 ICE candidate ─► server ─► 互相转发（trickle ICE，多轮）
建连成功 ─► 媒体 P2P 直连，server 退出该会话
```

## 信令消息类型（DataChannel 前的握手，走 WebSocket）

| type | 方向 | 说明 |
|------|------|------|
| `register` | 端→server | 设备注册，携带设备信息 / 连接码 |
| `connect` | 控制端→server | 发起连接，携带目标连接码 |
| `offer` / `answer` | 端↔端（server转发）| SDP 交换 |
| `candidate` | 端↔端（server转发）| ICE candidate |
| `bye` | 端→server | 挂断 / 断开会话 |

> 注：远程控制的**键鼠/触摸指令走 WebRTC DataChannel（P2P），不经过本服务**。服务端只负责建连前的信令。

## GoFrame 目录约定

| 目录 | 用途 |
|------|------|
| `api/` | 接口定义（请求/响应结构体，按模块+版本）|
| `internal/controller/` | 控制器，绑定路由、参数校验 |
| `internal/service/` | 业务逻辑（不使用 `logic/`）|
| `internal/model/` `dao/` | 数据模型与访问层（dao/do/entity 自动生成，勿手改）|
| `internal/cmd/` | 启动入口、路由注册 |
| `internal/consts/` | 常量（如连接码长度、消息 type）|
| `manifest/config/` | 配置文件 |



## 规范

- 数据库操作必须用 DO 对象（`internal/model/do/`），禁止 `g.Map`。
- 错误处理统一用 `gerror`。
- `created_at` / `updated_at` / `deleted_at` 由 ORM 自动维护，勿手动赋值。
- 优先复用 GoFrame 内置组件。
- code和errMsg等静态数据使用公共变量存储。
- 新增接口时，注意swagger也要测试是否新增成功。
- 删除使用硬删，不需要软删。
- 所有的数据库操作异常需要catch，如果有异常直接返回“操作异常”，不要直接在接口返回数据库sql执行错误。
- 列表接口统一支持分页，当前页面字段为page，size为pageSize。




## 测试验证

- 服务为热更新的，不需要重新启动，直接调用接口即可


