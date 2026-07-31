# Flutter 错误记录

## 1. MaterialPageRoute builder 中引用已被清空的对象

**问题表现**：点击设备列表连接成功后，进入 RemoteSessionPage 时崩溃：`Null check operator used on a null value`

**根因**：`Navigator.push` 后立即调用 `vm.reset()`，而 `MaterialPageRoute` 的 `builder` 是惰性执行的（在路由动画开始时才构建 widget）。此时 `vm.connectedDevice` 已被 `reset()` 设为 null，`vm.connectedDevice!` 触发空检查异常。

**解决方案**：在 push 之前先将需要的对象存到局部变量，再调 reset：
```dart
// 正确
final connectedDevice = vm.connectedDevice!;
vm.reset();
Navigator.of(context).push(
  MaterialPageRoute(builder: (_) => RemoteSessionPage(device: connectedDevice)),
);

// 错误
Navigator.of(context).push(
  MaterialPageRoute(builder: (_) => RemoteSessionPage(device: vm.connectedDevice!)),
);
vm.reset(); // builder 执行时 connectedDevice 已为 null
```

**避免规则**：`MaterialPageRoute.builder` 是惰性闭包，禁止在其中引用可能被外部清空的可变状态。传给路由的数据必须在 push 前提取为局部变量或 final 值。

---

## 2. runZonedGuarded 中调用 runApp 导致手势失效

**问题表现**：桌面端所有点击/切换组件无响应，控制台输出 `BindingBase.debugCheckZone` 警告。

**根因**：`WidgetsFlutterBinding.ensureInitialized()` 在 root zone 执行，而 `runApp` 在 `runZonedGuarded` 创建的子 zone 中执行。Flutter 的手势系统（GestureBinding）绑定在初始化时的 zone，事件回调在不同 zone 中注册时会被丢弃。

**解决方案**：`runApp` 必须与 `WidgetsFlutterBinding.ensureInitialized()` 在同一个 zone 中调用。错误日志收集改用 `FlutterError.onError`：
```dart
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // ... 初始化 ...
  FlutterError.onError = (details) { /* 记录错误 */ };
  runApp(const MyApp()); // 同一个 zone
}
```

**避免规则**：`runApp` 禁止放在 `runZonedGuarded` 的闭包内。如需全局错误捕获，使用 `FlutterError.onError`（同步错误）+ `PlatformDispatcher.instance.onError`（异步错误）。

---

## 3. WebRTC 信令消息未转发给被控端 ViewModel

**问题表现**：iOS 主控端发起连接后，offer/candidate 正常发送到服务端，但桌面端无任何 WebRTC 日志输出，无法建立 P2P 连接。

**根因**：`HomeViewModel` 独占了 signaling 的 `onMessage` 监听，`_handleWsMessage` 中只处理 `connect_request` 和 `connect_result`，`offer/candidate/answer/bye` 类型的消息被 switch 默认丢弃。`ControlledSessionViewModel` 虽有处理逻辑，但无法收到消息。

**解决方案**：在 `HomeViewModel._handleWsMessage` 中增加 `offer/candidate/answer/bye` 的 case，通过 `onWebRtcSignal` 回调转发给 `ControlledSessionViewModel.handleSignalingMessage()`。信令连接由 `HomeViewModel` 统一管理，`ControlledSessionViewModel` 不再自己连接信令。

**避免规则**：多个 ViewModel 共用同一信令通道时，消息分发必须在统一入口（消息路由器）中完成，确保每种消息类型都有明确的消费者。新增消息类型时，必须在路由器中注册转发规则。

---

## 4. 被控端 _handleOffer 因 sessionId 强制转型崩溃 + candidate 竞态丢失

**问题表现**：iOS 发送 offer 后桌面端收到但无任何响应（不发 answer），iOS 一直显示"正在连接"。桌面端日志只显示 `forwarding WebRTC signal: type=offer`，之后无后续。

**根因**：两个协同问题：

1. `_handleOffer` 第一行 `msg['sessionId'] as String` 强制转型，但 iOS 发送的 offer 消息没有 `sessionId` 字段。`null as String` 抛出 TypeError，整个方法崩溃。由于 `handleSignalingMessage` 返回 `Future<void>` 但调用方未 `await`，异常被静默吞掉。

2. Trickle ICE 机制下 candidate 可能在 offer 之前到达。`_handleCandidate` 中 `_pc?.addCandidate(...)` 在 `_pc` 为 null 时静默跳过（null-aware 调用），导致早到的 candidate 永久丢失。

**解决方案**：

1. `sessionId` 改为 nullable 带默认值：
```dart
final sessionId = msg['sessionId'] as String? ?? 'session-${DateTime.now().millisecondsSinceEpoch}';
```

2. 增加 candidate 缓冲区，offer 到达并创建 PeerConnection 后统一 apply：
```dart
final List<Map<String, dynamic>> _pendingCandidates = [];

Future<void> _handleCandidate(Map<String, dynamic> msg) async {
    if (_pc == null) {
        _pendingCandidates.add(candidateMap);
        return;
    }
    await _addIceCandidate(candidateMap);
}
```

3. `handleSignalingMessage` 加 try-catch + 日志，防止异步错误被静默吞掉。

**避免规则**：
- 信令消息字段解析必须用 `as Type?` + 空值兜底，禁止对可能缺失的字段做 `as String` 强制转型。
- WebRTC 被控端必须缓冲在 PeerConnection 创建前到达的 ICE candidate（Trickle ICE 不保证顺序）。
- 异步方法（返回 Future）的错误必须有消费者：要么 await + try-catch，要么在方法内部 try-catch 并记录日志。

---

## 5. DataChannel 控制消息 null 字段导致被控端丢弃有效指令

**问题表现**：iOS 主控端点击远程画面（tap 事件），被控端无任何鼠标点击响应。键盘文本输入也不生效。

**根因**：两个问题叠加：

1. iOS 发送 `tap` 事件时，`ControlEvent(type: tap)` 的 `button` 字段为 null，编码为 `{"t":"mc","x":0.5,"y":0.3}`（无 `b` 字段）。被控端解析时 `json['b'] as num?` 为 null，null guard `if (b == null) return` 直接丢弃了这个有效点击指令。实际上 button 缺失时应默认为 0（左键）。

2. 被控端 `_handleControlMessage` 的 switch 没有 `case 'text'` 分支，iOS 发送的文本输入指令 `{"t":"text","text":"..."}` 被忽略。

**解决方案**：

1. `mc` case 中 button 改为 null 兜底默认值：
```dart
final b = json['b'] as num? ?? 0;  // 缺失时默认左键
if (x == null || y == null) return; // 只检查坐标
```

2. 添加 `case 'text'` 处理：
```dart
case 'text':
  final text = json['text'] as String?;
  if (text == null || text.isEmpty) return;
  await _platform.inputInjection.injectText(text);
```

3. 在 `InputInjectionService` 接口添加 `injectText(String)` 方法，Swift 层通过 `CGEvent.keyboardSetUnicodeString` 逐字符注入（支持中文/emoji）。

**避免规则**：
- DataChannel 控制协议字段解析时，对有明确默认语义的字段（如 button 默认左键），必须用 `?? defaultValue` 兜底，不能因字段缺失直接丢弃整条有效指令。
- 新增控制事件类型（如 `text`）时，发送端和接收端必须同步实现，形成完整链路。
