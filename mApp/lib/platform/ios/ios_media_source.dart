import 'package:flutter/foundation.dart';

import '../interfaces/media_source_service.dart';

/// iOS 媒体源服务（摄像头/投屏）
///
/// mApp 作为主控端时不需要推送媒体流，保留接口即可。
/// 后续可扩展为摄像头共享功能。
class IosMediaSourceService implements MediaSourceService {
  @override
  bool get isCapturing => false;

  @override
  Future<void> startCapture() async {
    debugPrint('[IosMediaSource] startCapture (not implemented for controller)');
  }

  @override
  Future<void> stopCapture() async {
    debugPrint('[IosMediaSource] stopCapture');
  }
}
