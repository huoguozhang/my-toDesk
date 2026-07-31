import 'dart:convert';

import 'package:dio/dio.dart';

import '../logger_service.dart';
import '../log_level.dart';
import '../log_category.dart';

const _maxBodyLength = 2000;

String _truncate(dynamic body) {
  if (body == null) return '';
  final str = body is String ? body : jsonEncode(body);
  if (str.length <= _maxBodyLength) return str;
  return '${str.substring(0, _maxBodyLength)}...(truncated)';
}

/// Dio interceptor that logs network requests/responses with duration and body summaries.
class NetworkCollector extends Interceptor {
  NetworkCollector._();
  static final NetworkCollector instance = NetworkCollector._();

  static const _startTimeKey = '_log_start_ms';

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    options.extra[_startTimeKey] = DateTime.now().millisecondsSinceEpoch;
    handler.next(options);
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    final startMs = response.requestOptions.extra[_startTimeKey] as int?;
    final duration = startMs != null
        ? DateTime.now().millisecondsSinceEpoch - startMs
        : null;

    LoggerService.instance.log(
      LogLevel.info,
      LogCategory.network,
      'http_request',
      detail: {
        'url': response.requestOptions.uri.toString(),
        'method': response.requestOptions.method,
        'status': response.statusCode,
        'duration': duration,
        'requestBody': _truncate(response.requestOptions.data),
        'responseBody': _truncate(response.data),
      },
    );
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final startMs = err.requestOptions.extra[_startTimeKey] as int?;
    final duration = startMs != null
        ? DateTime.now().millisecondsSinceEpoch - startMs
        : null;

    LoggerService.instance.log(
      LogLevel.error,
      LogCategory.network,
      'http_error',
      detail: {
        'url': err.requestOptions.uri.toString(),
        'method': err.requestOptions.method,
        'status': err.response?.statusCode,
        'error': err.message,
        'duration': duration,
      },
    );
    handler.next(err);
  }
}
