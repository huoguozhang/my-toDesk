import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;

import 'log_entry.dart';

class LogDb {
  LogDb._();
  static final LogDb instance = LogDb._();

  Database? _db;

  Future<void> init() async {
    if (_db != null) return;

    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;

    final dir = await getApplicationSupportDirectory();
    final dbPath = p.join(dir.path, 'logs', 'app_logs.db');

    _db = await databaseFactory.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, version) async {
          await db.execute('''
            CREATE TABLE log_entries (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              timestamp TEXT NOT NULL,
              level INTEGER NOT NULL,
              category TEXT NOT NULL,
              event TEXT NOT NULL,
              detail TEXT
            )
          ''');
        },
      ),
    );
  }

  Future<void> insert(LogEntry entry) async {
    await _db?.insert('log_entries', entry.toDbMap());
  }

  Future<List<LogEntry>> query(DateTime start, DateTime end) async {
    if (_db == null) return [];

    final rows = await _db!.query(
      'log_entries',
      where: 'timestamp >= ? AND timestamp <= ?',
      whereArgs: [start.toIso8601String(), end.toIso8601String()],
      orderBy: 'timestamp ASC',
    );

    return rows.map((row) => LogEntry.fromDbMap(row)).toList();
  }

  Future<void> deleteOlderThan(DateTime threshold) async {
    await _db?.delete(
      'log_entries',
      where: 'timestamp < ?',
      whereArgs: [threshold.toIso8601String()],
    );
  }

  Future<void> close() async {
    await _db?.close();
    _db = null;
  }
}