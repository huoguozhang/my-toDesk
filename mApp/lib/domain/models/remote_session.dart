enum SessionState { idle, connecting, connected, disconnected, error }

class RemoteSession {
  final String sessionId;
  final String controllerDeviceId;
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