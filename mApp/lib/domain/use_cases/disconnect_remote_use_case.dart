import '../../platform/platform_services.dart';

/// 断开远程连接用例：关闭 PeerConnection + 信令断开。
class DisconnectRemoteUseCase {
  DisconnectRemoteUseCase({required PlatformServices platform})
      : _platform = platform;

  final PlatformServices _platform;

  Future<void> call(String sessionId) async {
    await _platform.rtc.disconnect();
    await _platform.signaling.disconnect();
  }
}