import 'dart:async';

import 'package:flutter/material.dart';
import 'package:logger/logger.dart';

import 'app.dart';
import 'core/di/app_dependencies.dart';
import 'core/utils/app_log.dart';

void main() {
  runZonedGuarded(() async {
    WidgetsFlutterBinding.ensureInitialized();
    await AppLog.init();

    await LoggerService.instance.init();
    ErrorCollector.instance.setup();
    LifecycleCollector.instance.attach();

    try {
      await AppDependencies.init();
    } catch (e) {
      AppLog.e('main', 'AppDependencies.init() failed', e);
    }
    runApp(const MToDeskApp());
  }, (error, stack) {
    LoggerService.instance.log(
      LogLevel.error,
      LogCategory.error,
      'zone_uncaught_error',
      detail: {
        'error': error.toString(),
        'stackTrace': stack.toString(),
      },
    );
  });
}
