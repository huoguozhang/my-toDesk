/// 控制事件类型
enum ControlEventType {
  tap,
  mouseMove,
  mouseDown,
  mouseUp,
  scroll,
  keyDown,
  keyUp,
  text,
}

/// 平台能力
enum PlatformCapability {
  webRtc,
  webView,
}

/// RTC 连接状态
enum RtcConnectionState {
  idle,
  connecting,
  connected,
  failed,
  disconnected,
}

/// 控制事件模型：归一化坐标（0~1），与被控端分辨率无关。
class ControlEvent {
  final ControlEventType type;
  final double? x;
  final double? y;
  final double? delta;
  final String? text;
  final int? button;
  final String? keyCode;
  final bool shift;
  final bool ctrl;
  final bool alt;
  final bool meta;

  const ControlEvent({
    required this.type,
    this.x,
    this.y,
    this.delta,
    this.text,
    this.button,
    this.keyCode,
    this.shift = false,
    this.ctrl = false,
    this.alt = false,
    this.meta = false,
  });

  /// 快捷工厂：键盘事件
  factory ControlEvent.key({
    required ControlEventType type,
    required String keyCode,
    bool shift = false,
    bool ctrl = false,
    bool alt = false,
    bool meta = false,
  }) {
    assert(type == ControlEventType.keyDown || type == ControlEventType.keyUp);
    return ControlEvent(
      type: type,
      keyCode: keyCode,
      shift: shift,
      ctrl: ctrl,
      alt: alt,
      meta: meta,
    );
  }

  /// 编码为紧凑 JSON，通过 DataChannel 发送给被控端。
  Map<String, dynamic> toJson() {
    final m = <String, dynamic>{};
    m['t'] = _typeToCode(type);

    switch (type) {
      case ControlEventType.scroll:
        // 滚轮事件：必须同时包含 dx 和 dy，被控端 null guard 要求两者存在
        m['dx'] = 0;
        m['dy'] = delta ?? 0;
        if (x != null) m['x'] = x;
        if (y != null) m['y'] = y;
        break;
      case ControlEventType.keyDown:
      case ControlEventType.keyUp:
        if (keyCode != null) m['k'] = keyCode;
        if (shift) m['s'] = true;
        if (ctrl) m['c'] = true;
        if (alt) m['a'] = true;
        if (meta) m['m'] = true;
        break;
      default:
        if (x != null) m['x'] = x;
        if (y != null) m['y'] = y;
        if (delta != null) m['dy'] = delta;
        if (text != null) m['text'] = text;
        if (button != null) m['b'] = button;
        break;
    }
    return m;
  }

  static String _typeToCode(ControlEventType type) {
    switch (type) {
      case ControlEventType.tap:
        return 'mc';
      case ControlEventType.mouseMove:
        return 'mm';
      case ControlEventType.mouseDown:
        return 'md';
      case ControlEventType.mouseUp:
        return 'mu';
      case ControlEventType.scroll:
        return 'ms';
      case ControlEventType.keyDown:
        return 'kd';
      case ControlEventType.keyUp:
        return 'ku';
      case ControlEventType.text:
        return 'text';
    }
  }
}
