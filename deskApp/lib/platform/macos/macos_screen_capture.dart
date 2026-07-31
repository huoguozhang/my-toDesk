import 'package:flutter_webrtc/flutter_webrtc.dart';

import '../interfaces/screen_capture_service.dart';

/// macOS 端侧代码：屏幕采集
///
/// 使用 flutter_webrtc 的 getDisplayMedia 采集屏幕。
/// 这是标准 WebRTC API，采集到的 MediaStream 可直接作为 video track 推送。
class MacosScreenCapture implements ScreenCaptureService {
  MediaStream? _stream;

  @override
  bool get isCapturing => _stream != null;

  @override
  Future<MediaStream> captureScreen() async {
    // getDisplayMedia 会弹出系统屏幕选择器（macOS 需要屏幕录制权限）
    // mediaConstraints 里 video: true 表示采集视频流
    _stream = await navigator.mediaDevices.getDisplayMedia({
      'video': {
        'mandatory': {
          'minFrameRate': '15',  // 最低 15fps，降低 CPU 占用
          'maxFrameRate': '30',
        },
      },
      'audio': false,  // 被控端不采集音频
    });
    return _stream!;
  }

  @override
  Future<void> stopCapture() async {
    _stream?.getTracks().forEach((track) => track.stop());
    _stream = null;
  }
}
