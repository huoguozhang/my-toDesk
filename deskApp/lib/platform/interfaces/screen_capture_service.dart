import 'package:flutter_webrtc/flutter_webrtc.dart';

/// 屏幕采集服务接口（路由代码）
///
/// 各平台在各自目录实现，方法名统一：
///   macos/macos_screen_capture.dart → MacosScreenCapture
///   windows/windows_screen_capture.dart → WindowsScreenCapture
abstract class ScreenCaptureService {
  /// 采集屏幕，返回可推入 WebRTC 的 MediaStream
  Future<MediaStream> captureScreen();

  /// 停止采集，释放资源
  Future<void> stopCapture();

  /// 当前是否正在采集
  bool get isCapturing;
}
