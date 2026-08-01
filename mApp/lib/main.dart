import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:logger/logger.dart';

import 'app.dart';
import 'core/di/app_dependencies.dart';
import 'core/utils/app_log.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppLog.init();

  try {
    await LoggerService.instance.init();
    ErrorCollector.instance.setup();
    LifecycleCollector.instance.attach();
  } catch (e) {
    AppLog.e('main', 'Logger init failed (app continues)', e);
  }

  // 全局异步错误捕获（替代 runZonedGuarded，避免手势/键盘跨 zone 崩溃）
  PlatformDispatcher.instance.onError = (error, stack) {
    LoggerService.instance.log(
      LogLevel.error,
      LogCategory.error,
      'platform_uncaught_error',
      detail: {
        'error': error.toString(),
        'stackTrace': stack.toString(),
      },
    );
    return true;
  };

  // 同步 Flutter 错误捕获
  FlutterError.onError = (details) {
    LoggerService.instance.log(
      LogLevel.error,
      LogCategory.error,
      'flutter_error',
      detail: {
        'error': details.exceptionAsString(),
        'stackTrace': details.stack?.toString() ?? '',
      },
    );
  };

  try {
    await AppDependencies.init();
  } catch (e) {
    AppLog.e('main', 'AppDependencies.init() failed', e);
  }

  runApp(const MToDeskApp());
}
