import 'dart:io';

import 'platform_services.dart';
import 'macos/macos_platform.dart';
import 'stub/stub_platform.dart';

/// 根据运行平台，选择对应的平台实现（策略模式入口）
///
/// 扩展 Windows：添加 windows/windows_platform.dart，
/// 在这里加 else if (Platform.isWindows) 分支即可。
class PlatformFactory {
  PlatformFactory._();

  static PlatformServices create() {
    if (Platform.isMacOS) {
      return MacosPlatform();
    }
    // TODO: else if (Platform.isWindows) return WindowsPlatform();
    return StubPlatform();
  }
}
