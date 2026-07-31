import 'package:flutter/material.dart';
import 'package:logger/logger.dart';

import 'app.dart';
import 'core/di/app_dependencies.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await LoggerService.instance.init();
  ErrorCollector.instance.setup();
  LifecycleCollector.instance.attach();

  try {
    await AppDependencies.init();
  } catch (e) {
    debugPrint('AppDependencies.init() failed: $e');
  }

  FlutterError.onError = (details) {
    LoggerService.instance.log(
      LogLevel.error,
      LogCategory.error,
      'flutter_error',
      detail: {
        'error': details.exceptionAsString(),
        'stackTrace': details.stack.toString(),
      },
    );
  };

  runApp(const DeskApp());
}
