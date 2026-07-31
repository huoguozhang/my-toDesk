import 'package:flutter/widgets.dart';

import '../logger_service.dart';
import '../log_level.dart';
import '../log_category.dart';

/// Collects app lifecycle events (foreground, background, ready).
class LifecycleCollector with WidgetsBindingObserver {
  LifecycleCollector._();
  static final LifecycleCollector instance = LifecycleCollector._();

  bool _attached = false;

  void attach() {
    if (_attached) return;
    WidgetsBinding.instance.addObserver(this);
    _attached = true;
    LoggerService.instance.log(
      LogLevel.info,
      LogCategory.lifecycle,
      'flutter_ready',
    );
  }

  void detach() {
    if (!_attached) return;
    WidgetsBinding.instance.removeObserver(this);
    _attached = false;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        LoggerService.instance.log(
          LogLevel.info,
          LogCategory.lifecycle,
          'app_foreground',
        );
        break;
      case AppLifecycleState.paused:
        LoggerService.instance.log(
          LogLevel.info,
          LogCategory.lifecycle,
          'app_background',
        );
        break;
      default:
        LoggerService.instance.log(
          LogLevel.info,
          LogCategory.lifecycle,
          'app_lifecycle_changed',
          detail: {'state': state.name},
        );
    }
  }
}
