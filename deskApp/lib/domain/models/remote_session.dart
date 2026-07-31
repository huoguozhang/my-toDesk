/// 远程会话状态
enum SessionState { idle, connecting, connected, disconnected, error }

/// 远程会话模型（被控端视角）
class RemoteSession {
  final String sessionId;
  final String controllerDeviceId;  // 主控端设备 ID
  final SessionState state;

  const RemoteSession({
    required this.sessionId,
    required this.controllerDeviceId,
    required this.state,
  });

  RemoteSession copyWith({SessionState? state}) => RemoteSession(
        sessionId: sessionId,
        controllerDeviceId: controllerDeviceId,
        state: state ?? this.state,
      );
}
