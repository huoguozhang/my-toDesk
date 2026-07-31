import 'dart:io';

import '../core/utils/app_log.dart';
import 'ios/ios_platform.dart';
import 'platform_services.dart';
import 'stub/stub_platform.dart';

/// 根据运行平台选择对应的平台实现（策略模式入口）
class PlatformFactory {
  PlatformFactory._();

  static PlatformServices create() {
    AppLog.d('PlatformFactory', 'isIOS=${Platform.isIOS}, isMacOS=${Platform.isMacOS}, isAndroid=${Platform.isAndroid}');
    if (Platform.isAndroid) {
      return StubPlatform();
    }
    if (Platform.isIOS || Platform.isMacOS) {
      AppLog.d('PlatformFactory', '→ IosPlatform');
      return IosPlatform();
    }
    AppLog.d('PlatformFactory', '→ StubPlatform (fallback)');
    return StubPlatform();
  }
}