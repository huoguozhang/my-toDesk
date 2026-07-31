import 'dart:convert';

import 'log_level.dart';
import 'log_category.dart';

class LogEntry {
  final int? id;
  final DateTime timestamp;
  final LogLevel level;
  final LogCategory category;
  final String event;
  final Map<String, dynamic>? detail;

  LogEntry({
    this.id,
    required this.timestamp,
    required this.level,
    required this.category,
    required this.event,
    this.detail,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'timestamp': timestamp.toIso8601String(),
      'level': level.value,
      'category': category.name,
      'event': event,
      'detail': detail,
    };
  }

  factory LogEntry.fromJson(Map<String, dynamic> json) {
    return LogEntry(
      id: json['id'] as int?,
      timestamp: DateTime.parse(json['timestamp'] as String),
      level: LogLevel.values.firstWhere((e) => e.value == json['level']),
      category: LogCategory.values.firstWhere((e) => e.name == json['category']),
      event: json['event'] as String,
      detail: json['detail'] as Map<String, dynamic>?,
    );
  }

  Map<String, dynamic> toDbMap() {
    return {
      'timestamp': timestamp.toIso8601String(),
      'level': level.value,
      'category': category.name,
      'event': event,
      'detail': detail != null ? jsonEncode(detail) : null,
    };
  }

  factory LogEntry.fromDbMap(Map<String, dynamic> map) {
    return LogEntry(
      id: map['id'] as int?,
      timestamp: DateTime.parse(map['timestamp'] as String),
      level: LogLevel.values.firstWhere((e) => e.value == map['level']),
      category: LogCategory.values.firstWhere((e) => e.name == map['category']),
      event: map['event'] as String,
      detail: map['detail'] != null
          ? jsonDecode(map['detail'] as String) as Map<String, dynamic>
          : null,
    );
  }
}
