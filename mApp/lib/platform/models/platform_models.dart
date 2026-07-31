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

  const ControlEvent({
    required this.type,
    this.x,
    this.y,
    this.delta,
    this.text,
    this.button,
  });

  /// 编码为紧凑 JSON，通过 DataChannel 发送给被控端。
  Map<String, dynamic> toJson() {
    final m = <String, dynamic>{};
    m['t'] = _typeToCode(type);
    if (x != null) m['x'] = x;
    if (y != null) m['y'] = y;
    if (delta != null) m['dy'] = delta;
    if (text != null) m['text'] = text;
    if (button != null) m['b'] = button;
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