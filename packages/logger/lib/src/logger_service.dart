import 'log_level.dart';
import 'log_category.dart';
import 'log_entry.dart';
import 'log_db.dart';
import 'uploader/log_uploader.dart';

class LoggerService {
  LoggerService._();
  static final LoggerService instance = LoggerService._();

  bool _initialized = false;

  Future<void> init() async {
    if (_initialized) return;
    await LogDb.instance.init();
    await cleanup();
    _initialized = true;
  }

  void log(
    LogLevel level,
    LogCategory category,
    String event, {
    Map<String, dynamic>? detail,
  }) {
    final entry = LogEntry(
      timestamp: DateTime.now(),
      level: level,
      category: category,
      event: event,
      detail: detail,
    );
    // Fire-and-forget, internal try-catch to prevent crashes
    _safeInsert(entry);
  }

  Future<void> _safeInsert(LogEntry entry) async {
    try {
      await LogDb.instance.insert(entry);
    } catch (_) {
      // Silently ignore to prevent app crashes
    }
  }

  void info(LogCategory category, String event, {Map<String, dynamic>? detail}) {
    log(LogLevel.info, category, event, detail: detail);
  }

  void warn(LogCategory category, String event, {Map<String, dynamic>? detail}) {
    log(LogLevel.warn, category, event, detail: detail);
  }

  void error(LogCategory category, String event, {Map<String, dynamic>? detail}) {
    log(LogLevel.error, category, event, detail: detail);
  }

  Future<List<LogEntry>> query(DateTime start, DateTime end) {
    return LogDb.instance.query(start, end);
  }

  /// Query logs in time range, upload to server, return logId from server response.
  Future<String?> upload({
    required String baseUrl,
    required String token,
    required String deviceCode,
    required String platform,
    String? appVersion,
    required DateTime start,
    required DateTime end,
    String uploadPath = '/d-app/log/upload',
  }) async {
    final entries = await LogDb.instance.query(start, end);
    if (entries.isEmpty) return null;

    return LogUploader.instance.upload(
      baseUrl: baseUrl,
      token: token,
      deviceCode: deviceCode,
      platform: platform,
      appVersion: appVersion,
      entries: entries,
      uploadPath: uploadPath,
    );
  }

  Future<void> cleanup({int retainDays = 7}) async {
    final threshold = DateTime.now().subtract(Duration(days: retainDays));
    await LogDb.instance.deleteOlderThan(threshold);
  }
}