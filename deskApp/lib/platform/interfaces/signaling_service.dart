/// 信令服务接口（路由代码）
///
/// 负责与 server WebSocket 建立信令通道，收发 SDP / ICE candidate
abstract class SignalingService {
  /// 连接信令服务器
  /// [deviceId] 本机设备 ID，[connectionCode] 本机连接码
  Future<void> connect({required String deviceId, required String connectionCode});

  /// 断开连接
  Future<void> disconnect();

  /// 发送消息到服务端（服务端负责转发）
  Future<void> send(Map<String, dynamic> message);

  /// 收到信令消息的回调
  Stream<Map<String, dynamic>> get onMessage;

  /// 连接状态变化回调
  Stream<SignalingState> get onStateChange;

  bool get isConnected;
}

enum SignalingState { connecting, connected, disconnected, error }
