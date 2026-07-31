# Go/Server 错误记录

## 1. WebRTC ICE candidate/answer 消息路由失败导致 P2P 永远建不起来

**问题表现**：iOS 发起连接后，connect_request/connect_result 流程正常（鉴权通过），但 WebRTC P2P 始终建立不了。iOS 一直显示"正在连接"，桌面端收到 offer 但 answer 和 candidate 互相收不到。

**根因**：三个协同 bug 导致 SDP/ICE 消息双向都无法送达：

1. **服务端 `handleControlMessage` 的 candidate/bye 路由只用 `FindByDeviceID`**：iOS 不知道桌面端的真实 deviceID（`desk-<timestamp>`），只知道连接码（如 `751452576`），发 candidate 时 `to` 填连接码。服务端只调 `FindByDeviceID("751452576")` → 查不到 → 消息丢弃。
2. **桌面端 `ControlledSessionViewModel` 发 answer/candidate 时不带 `to` 字段**：服务端 `handleDeskMessage` 检查 `if sig.To != ""` → 为空 → 消息丢弃。
3. **服务端 `handleDeskMessage` 的 default 分支也只用 `FindByDeviceID`**：同问题 1，缺少 fallback。

**解决方案**：

1. 服务端：`handleControlMessage` 和 `handleDeskMessage` 中，`FindByDeviceID` 失败后 fallback `FindByCode`：
```go
if target, ok := hub.FindByDeviceID(sig.To); ok {
    target.Write(data)
} else if target, ok := hub.FindByCode(sig.To); ok {
    target.Write(data)
}
```

2. 桌面端 `ControlledSessionViewModel`：保存 offer 中的 `from`（主控端 deviceID），answer 和 candidate 都带上 `to` 字段：
```dart
_controllerDeviceId = msg['from'] as String;
// answer
_platform.signaling.send({'type': 'answer', 'to': _controllerDeviceId, 'sdp': ...});
// candidate
_platform.signaling.send({'type': 'candidate', 'to': _controllerDeviceId, 'candidate': ...});
```

3. 服务端对缺少 `to` 字段的消息打 Warning 日志，方便快速定位。

**避免规则**：
- 信令消息必须携带明确的路由信息（`to` 字段），不能依赖上下文推断。
- 路由查找必须同时支持 deviceID 和 connectionCode 两种 key（因为不同端对对方的标识可能不同）。
- 每新增一种信令消息类型，必须在 e2e 测试中覆盖完整的双向转发路径，确认消息能从发送方到达接收方。

---
