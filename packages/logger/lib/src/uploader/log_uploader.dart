import 'package:dio/dio.dart';

import '../log_entry.dart';

class LogUploader {
  LogUploader._();
  static final LogUploader instance = LogUploader._();

  /// Upload log entries to server, return logId on success.
  /// [uploadPath] defaults to '/d-app/log/upload', override for other platforms.
  Future<String?> upload({
    required String baseUrl,
    required String token,
    required String deviceCode,
    required String platform,
    String? appVersion,
    required List<LogEntry> entries,
    String uploadPath = '/d-app/log/upload',
  }) async {
    try {
      final dio = Dio(BaseOptions(
        baseUrl: baseUrl,
        headers: {
          'Authorization': 'Bearer $token',
        },
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 30),
      ));

      final response = await dio.post(
        uploadPath,
        data: {
          'deviceCode': deviceCode,
          'platform': platform,
          if (appVersion != null) 'appVersion': appVersion,
          'entries': entries.map((e) => e.toJson()).toList(),
        },
      );

      if (response.statusCode == 200) {
        final data = response.data as Map<String, dynamic>;
        return data['data']?['logId'] as String?;
      }
      return null;
    } catch (_) {
      return null;
    }
  }
}
