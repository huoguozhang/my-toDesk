import 'package:flutter/foundation.dart';

import '../logger_service.dart';
import '../log_level.dart';
import '../log_category.dart';

const _maxStackLength = 2000;

String _truncateStack(StackTrace? stack) {
  if (stack == null) return '';
  final str = stack.toString();
  if (str.length <= _maxStackLength) return str;
  return '${str.substring(0, _maxStackLength)}...(truncated)';
}

/// Collects uncaught Flutter and platform errors.
class ErrorCollector {
  ErrorCollector._();
  static final ErrorCollector instance = ErrorCollector._();

  bool _attached = false;

  void setup() {
    if (_attached) return;

    FlutterError.onError = (details) {
      LoggerService.instance.log(
        LogLevel.error,
        LogCategory.error,
        'uncaught_error',
        detail: {
          'error': details.exceptionAsString(),
          'stackTrace': _truncateStack(details.stack),
          'library': details.library,
        },
      );
      FlutterError.presentError(details);
    };

    PlatformDispatcher.instance.onError = (error, stack) {
      LoggerService.instance.log(
        LogLevel.error,
        LogCategory.error,
        'uncaught_error',
        detail: {
          'error': error.toString(),
          'stackTrace': _truncateStack(stack),
        },
      );
      return true;
    };

    _attached = true;
  }
}
