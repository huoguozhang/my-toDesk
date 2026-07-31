import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// deskApp 调试日志工具
///
/// 版本号从 assets/build_version.txt 读取，由 Claude 在每次代码变更时递增。
/// 日志格式: deskApp-版本号-[tag] message
class AppLog {
  AppLog._();

  static String _version = '?';

  /// 初始化，读取版本号（在 main 中调用）
  static Future<void> init() async {
    try {
      final content = await rootBundle.loadString('assets/build_version.txt');
      _version = content.trim();
    } catch (_) {
      _version = '?';
    }
    debugPrint('deskApp-$_version-[AppLog] initialized');
  }

  /// 调试日志
  static void d(String tag, String message) {
    debugPrint('deskApp-$_version-[$tag] $message');
  }

  /// 错误日志
  static void e(String tag, String message, [Object? error]) {
    debugPrint('deskApp-$_version-[$tag][ERROR] $message${error != null ? ' | $error' : ''}');
  }
}
