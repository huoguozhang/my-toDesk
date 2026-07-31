import 'package:flutter/widgets.dart';

import '../logger_service.dart';
import '../log_level.dart';
import '../log_category.dart';

/// Collects page navigation events via NavigatorObserver.
class NavigationCollector extends NavigatorObserver {
  NavigationCollector._();
  static final NavigationCollector instance = NavigationCollector._();

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    LoggerService.instance.log(
      LogLevel.info,
      LogCategory.page,
      'page_enter',
      detail: {
        'route': route.settings.name ?? 'unknown',
      },
    );
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    LoggerService.instance.log(
      LogLevel.info,
      LogCategory.page,
      'page_leave',
      detail: {
        'route': route.settings.name ?? 'unknown',
      },
    );
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    LoggerService.instance.log(
      LogLevel.info,
      LogCategory.page,
      'page_enter',
      detail: {
        'route': newRoute?.settings.name ?? 'unknown',
        'replaced': oldRoute?.settings.name,
      },
    );
  }
}
