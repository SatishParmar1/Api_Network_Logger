import 'dart:developer' as developer;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import '../models/api_log_entry.dart';
import '../models/navigation_log.dart';
import '../models/system_trace_log.dart';
import '../models/heatmap_event.dart';
import '../utils/log_search.dart';
import 'log_storage.dart';

/// Standard SQLite backed LogStorage implementation.
/// Employs a robust Dart lock-queue for transactional sequential writes,
/// automatic indexed columns, and gracefully isolated DB exception handlers.
///
/// `sqflite` itself supports Android, iOS and macOS. On Windows and Linux, add
/// `sqflite_common_ffi` and set `databaseFactory = databaseFactoryFfi` before
/// `ApiLogger.instance.init()`.
class SqfliteLogStorage implements LogStorage {
  /// Full path of the database file. Defaults to a file in the app's documents folder.
  final String? databasePath;

  SqfliteLogStorage({this.databasePath});

  Database? _database;
  Future<void> _lock = Future.value();

  static const String _dbName = 'api_logger_flutter.db';
  static const int _dbVersion = 3;

  /// How many rows a search reads at a time.
  static const int _searchBatchSize = 50;

  // Table names
  static const String tableApiLogs = 'api_logs';
  static const String tableNavigationLogs = 'navigation_logs';
  static const String tableSystemTraces = 'system_traces';
  static const String tableHeatmapEvents = 'heatmap_events';

  /// Serializes database transactions to guarantee concurrency safety.
  Future<T> _enqueue<T>(Future<T> Function() action) {
    final completer = Future<T>.sync(() {
      final result = _lock.then((_) => action(), onError: (e, stack) {
        developer.log('API Logger: Lock operation error: $e', error: e, stackTrace: stack);
        return action();
      });
      return result;
    });
    _lock = completer.then((_) => null, onError: (_) => null);
    return completer;
  }

  /// Opens the database. Throws when SQLite is not available, so the caller can react.
  @override
  Future<void> init() async {
    await _enqueue(() async {
      if (_database != null) return;
      final dbPath = databasePath ?? p.join((await getApplicationDocumentsDirectory()).path, _dbName);

      _database = await openDatabase(
        dbPath,
        version: _dbVersion,
        onCreate: _onCreate,
        onUpgrade: _onUpgrade,
      );
    });
  }

  Future<void> _onCreate(Database db, int version) async {
    // API Logs table
    await db.execute('''
      CREATE TABLE $tableApiLogs (
        id TEXT PRIMARY KEY,
        method TEXT NOT NULL,
        url TEXT NOT NULL,
        request_headers TEXT NOT NULL,
        request_body BLOB,
        status_code INTEGER,
        response_headers TEXT,
        response_body BLOB,
        duration_ms INTEGER NOT NULL,
        error TEXT,
        timestamp TEXT NOT NULL,
        is_offline INTEGER NOT NULL DEFAULT 0,
        is_compressed INTEGER NOT NULL DEFAULT 0,
        device_context TEXT
      )
    ''');

    // Navigation Logs table
    await db.execute('''
      CREATE TABLE $tableNavigationLogs (
        id TEXT PRIMARY KEY,
        from_route TEXT,
        to_route TEXT NOT NULL,
        arguments TEXT,
        timestamp TEXT NOT NULL
      )
    ''');

    // System Traces table
    await db.execute('''
      CREATE TABLE $tableSystemTraces (
        id TEXT PRIMARY KEY,
        event_type TEXT NOT NULL,
        data TEXT NOT NULL,
        timestamp TEXT NOT NULL
      )
    ''');

    // Indexes for fast timestamp lookups
    await db.execute('CREATE INDEX idx_api_logs_timestamp ON $tableApiLogs (timestamp)');
    await db.execute('CREATE INDEX idx_nav_logs_timestamp ON $tableNavigationLogs (timestamp)');
    await db.execute('CREATE INDEX idx_system_traces_timestamp ON $tableSystemTraces (timestamp)');

    // Heatmap Events table
    await db.execute('''
      CREATE TABLE $tableHeatmapEvents (
        id TEXT PRIMARY KEY,
        x REAL NOT NULL,
        y REAL NOT NULL,
        screen_width REAL NOT NULL,
        screen_height REAL NOT NULL,
        route TEXT NOT NULL,
        timestamp TEXT NOT NULL
      )
    ''');
    await db.execute('CREATE INDEX idx_heatmap_events_timestamp ON $tableHeatmapEvents (timestamp)');
    
    // Index for filtering on methods/status_codes
    await db.execute('CREATE INDEX idx_api_logs_method ON $tableApiLogs (method)');
    await db.execute('CREATE INDEX idx_api_logs_status ON $tableApiLogs (status_code)');
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    developer.log('API Logger: Database upgrading from $oldVersion to $newVersion');
    if (oldVersion < 2) {
      try {
        await db.execute('''
          CREATE TABLE IF NOT EXISTS $tableSystemTraces (
            id TEXT PRIMARY KEY,
            event_type TEXT NOT NULL,
            data TEXT NOT NULL,
            timestamp TEXT NOT NULL
          )
        ''');
        await db.execute('CREATE INDEX IF NOT EXISTS idx_system_traces_timestamp ON $tableSystemTraces (timestamp)');
        developer.log('API Logger: Database successfully upgraded to V2. Created system_traces table.');
      } catch (e, stack) {
        developer.log('API Logger: Failed to upgrade database to V2.', error: e, stackTrace: stack);
      }
    }
    if (oldVersion < 3) {
      try {
        await db.execute('''
          CREATE TABLE IF NOT EXISTS $tableHeatmapEvents (
            id TEXT PRIMARY KEY,
            x REAL NOT NULL,
            y REAL NOT NULL,
            screen_width REAL NOT NULL,
            screen_height REAL NOT NULL,
            route TEXT NOT NULL,
            timestamp TEXT NOT NULL
          )
        ''');
        await db.execute('CREATE INDEX IF NOT EXISTS idx_heatmap_events_timestamp ON $tableHeatmapEvents (timestamp)');
        developer.log('API Logger: Database successfully upgraded to V3. Created heatmap_events table.');
      } catch (e, stack) {
        developer.log('API Logger: Failed to upgrade database to V3.', error: e, stackTrace: stack);
      }
    }
  }

  @override
  Future<void> insertApiLog(ApiLogEntry entry) async {
    await _enqueue(() async {
      final db = _database;
      if (db == null) return;
      try {
        await db.insert(
          tableApiLogs,
          entry.toDbMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      } catch (e, stack) {
        developer.log('API Logger: Failed to insert API log.', error: e, stackTrace: stack);
      }
    });
  }

  @override
  Future<void> insertNavigationLog(NavigationLog entry) async {
    await _enqueue(() async {
      final db = _database;
      if (db == null) return;
      try {
        await db.insert(
          tableNavigationLogs,
          entry.toDbMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      } catch (e, stack) {
        developer.log('API Logger: Failed to insert navigation log.', error: e, stackTrace: stack);
      }
    });
  }

  @override
  Future<void> insertSystemTrace(SystemTraceLog entry) async {
    await _enqueue(() async {
      final db = _database;
      if (db == null) return;
      try {
        await db.insert(
          tableSystemTraces,
          entry.toDbMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      } catch (e, stack) {
        developer.log('API Logger: Failed to insert system trace log.', error: e, stackTrace: stack);
      }
    });
  }

  @override
  Future<void> insertHeatmapEvent(HeatmapEvent entry) async {
    await _enqueue(() async {
      final db = _database;
      if (db == null) return;
      try {
        await db.insert(
          tableHeatmapEvents,
          entry.toDbMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      } catch (e, stack) {
        developer.log('API Logger: Failed to insert heatmap event.', error: e, stackTrace: stack);
      }
    });
  }

  @override
  Future<List<ApiLogEntry>> getApiLogs({
    DateTime? from,
    DateTime? to,
    int? limit,
    int? offset,
    String? method,
    List<int>? statusCodes,
    String? searchQuery,
    int? minDurationMs,
    bool? hasError,
  }) async {
    final db = _database;
    if (db == null) return [];

    try {
      final conditions = <String>[];
      final args = <dynamic>[];

      if (from != null) {
        conditions.add('timestamp >= ?');
        args.add(from.toIso8601String());
      }
      if (to != null) {
        conditions.add('timestamp <= ?');
        args.add(to.toIso8601String());
      }
      if (method != null && method.isNotEmpty) {
        conditions.add('method = ?');
        args.add(method.toUpperCase());
      }
      if (statusCodes != null && statusCodes.isNotEmpty) {
        final placeholders = List.filled(statusCodes.length, '?').join(',');
        conditions.add('status_code IN ($placeholders)');
        args.addAll(statusCodes);
      }
      if (minDurationMs != null) {
        conditions.add('duration_ms >= ?');
        args.add(minDurationMs);
      }
      if (hasError != null) {
        if (hasError) {
          conditions.add('(error IS NOT NULL OR (status_code >= 400 AND status_code IS NOT NULL))');
        } else {
          conditions.add('(error IS NULL AND (status_code < 400 OR status_code IS NULL))');
        }
      }
      final search = searchQuery?.trim() ?? '';
      if (search.isNotEmpty) {
        // SQLite cannot look inside compressed bodies, so those rows are checked in _searchApiLogs
        final pattern = '%${search.replaceAllMapped(RegExp(r'[\\%_]'), (m) => '\\${m[0]}')}%';
        const like = "LIKE ? ESCAPE '\\'";
        conditions.add('(is_compressed = 1 OR url $like OR request_body $like OR response_body $like OR error $like)');
        args.addAll([pattern, pattern, pattern, pattern]);
      }

      final whereClause = conditions.isNotEmpty ? conditions.join(' AND ') : null;

      if (search.isNotEmpty) {
        return await _searchApiLogs(db, whereClause!, args, search.toLowerCase(), limit: limit, offset: offset ?? 0);
      }

      final maps = await db.query(
        tableApiLogs,
        where: whereClause,
        whereArgs: args,
        orderBy: 'timestamp DESC',
        limit: limit,
        offset: offset,
      );

      return maps.map((m) => ApiLogEntry.fromDbMap(m)).toList();
    } catch (e, stack) {
      developer.log('API Logger: Error reading API logs.', error: e, stackTrace: stack);
      return [];
    }
  }

  /// Reads the rows matching [where] in batches and keeps compressed ones only if
  /// their unpacked text contains [query]. Paging therefore counts real matches.
  Future<List<ApiLogEntry>> _searchApiLogs(
    Database db,
    String where,
    List<dynamic> args,
    String query, {
    required int? limit,
    required int offset,
  }) async {
    final results = <ApiLogEntry>[];
    var matched = 0;

    for (var rowOffset = 0;; rowOffset += _searchBatchSize) {
      final rows = await db.query(
        tableApiLogs,
        where: where,
        whereArgs: args,
        orderBy: 'timestamp DESC',
        limit: _searchBatchSize,
        offset: rowOffset,
      );

      for (final row in rows) {
        if (limit != null && results.length >= limit) return results;
        final entry = ApiLogEntry.fromDbMap(row);
        if (entry.isCompressed && !entryContains(entry, query)) continue;
        if (matched++ >= offset) results.add(entry);
      }

      if (rows.length < _searchBatchSize || (limit != null && results.length >= limit)) return results;
    }
  }

  @override
  Future<List<NavigationLog>> getNavigationLogs({
    DateTime? from,
    DateTime? to,
    int? limit,
    int? offset,
  }) async {
    final db = _database;
    if (db == null) return [];

    try {
      final conditions = <String>[];
      final args = <dynamic>[];

      if (from != null) {
        conditions.add('timestamp >= ?');
        args.add(from.toIso8601String());
      }
      if (to != null) {
        conditions.add('timestamp <= ?');
        args.add(to.toIso8601String());
      }

      final whereClause = conditions.isNotEmpty ? conditions.join(' AND ') : null;

      final maps = await db.query(
        tableNavigationLogs,
        where: whereClause,
        whereArgs: args,
        orderBy: 'timestamp DESC',
        limit: limit,
        offset: offset,
      );

      return maps.map((m) => NavigationLog.fromDbMap(m)).toList();
    } catch (e, stack) {
      developer.log('API Logger: Error reading navigation logs.', error: e, stackTrace: stack);
      return [];
    }
  }

  @override
  Future<List<SystemTraceLog>> getSystemTraces({
    DateTime? from,
    DateTime? to,
    int? limit,
    int? offset,
  }) async {
    final db = _database;
    if (db == null) return [];

    try {
      final conditions = <String>[];
      final args = <dynamic>[];

      if (from != null) {
        conditions.add('timestamp >= ?');
        args.add(from.toIso8601String());
      }
      if (to != null) {
        conditions.add('timestamp <= ?');
        args.add(to.toIso8601String());
      }

      final whereClause = conditions.isNotEmpty ? conditions.join(' AND ') : null;

      final maps = await db.query(
        tableSystemTraces,
        where: whereClause,
        whereArgs: args,
        orderBy: 'timestamp DESC',
        limit: limit,
        offset: offset,
      );

      return maps.map((m) => SystemTraceLog.fromDbMap(m)).toList();
    } catch (e, stack) {
      developer.log('API Logger: Error reading system trace logs.', error: e, stackTrace: stack);
      return [];
    }
  }

  @override
  Future<List<HeatmapEvent>> getHeatmapEvents({
    String? route,
    DateTime? from,
    DateTime? to,
    int? limit,
    int? offset,
  }) async {
    final db = _database;
    if (db == null) return [];

    try {
      final conditions = <String>[];
      final args = <dynamic>[];

      if (route != null && route.isNotEmpty) {
        conditions.add('route = ?');
        args.add(route);
      }
      if (from != null) {
        conditions.add('timestamp >= ?');
        args.add(from.toIso8601String());
      }
      if (to != null) {
        conditions.add('timestamp <= ?');
        args.add(to.toIso8601String());
      }

      final whereClause = conditions.isNotEmpty ? conditions.join(' AND ') : null;

      final maps = await db.query(
        tableHeatmapEvents,
        where: whereClause,
        whereArgs: args,
        orderBy: 'timestamp DESC',
        limit: limit,
        offset: offset,
      );

      return maps.map((m) => HeatmapEvent.fromDbMap(m)).toList();
    } catch (e, stack) {
      developer.log('API Logger: Error reading heatmap events.', error: e, stackTrace: stack);
      return [];
    }
  }

  @override
  Future<void> deleteOlderThan(DateTime cutoff) async {
    await _enqueue(() async {
      final db = _database;
      if (db == null) return;
      try {
        final cutoffStr = cutoff.toIso8601String();
        final deletedApi = await db.delete(
          tableApiLogs,
          where: 'timestamp < ?',
          whereArgs: [cutoffStr],
        );
        final deletedNav = await db.delete(
          tableNavigationLogs,
          where: 'timestamp < ?',
          whereArgs: [cutoffStr],
        );
        final deletedSystem = await db.delete(
          tableSystemTraces,
          where: 'timestamp < ?',
          whereArgs: [cutoffStr],
        );
        final deletedHeatmap = await db.delete(
          tableHeatmapEvents,
          where: 'timestamp < ?',
          whereArgs: [cutoffStr],
        );
        if (deletedApi > 0 || deletedNav > 0 || deletedSystem > 0 || deletedHeatmap > 0) {
          developer.log('API Logger: Auto-purged old records. API logs: $deletedApi, Nav logs: $deletedNav, System traces: $deletedSystem, Heatmap events: $deletedHeatmap');
        }
      } catch (e, stack) {
        developer.log('API Logger: Failed to purge old records.', error: e, stackTrace: stack);
      }
    });
  }

  @override
  Future<void> clearAll() async {
    await _enqueue(() async {
      final db = _database;
      if (db == null) return;
      try {
        await db.transaction((txn) async {
          await txn.delete(tableApiLogs);
          await txn.delete(tableNavigationLogs);
          await txn.delete(tableSystemTraces);
          await txn.delete(tableHeatmapEvents);
        });
        developer.log('API Logger: All stored logs cleared successfully.');
      } catch (e, stack) {
        developer.log('API Logger: Failed to clear logs database.', error: e, stackTrace: stack);
      }
    });
  }

  @override
  Future<void> clearHeatmapEvents({DateTime? before, String? route}) async {
    await _enqueue(() async {
      final db = _database;
      if (db == null) return;
      try {
        final conditions = <String>[];
        final args = <dynamic>[];

        if (before != null) {
          conditions.add('timestamp < ?');
          args.add(before.toIso8601String());
        }
        if (route != null && route != 'All') {
          conditions.add('route = ?');
          args.add(route);
        }

        final whereClause = conditions.isNotEmpty ? conditions.join(' AND ') : null;
        await db.delete(tableHeatmapEvents, where: whereClause, whereArgs: args);
      } catch (e, stack) {
        developer.log('API Logger: Failed to clear filtered heatmap events.', error: e, stackTrace: stack);
      }
    });
  }

  @override
  Future<void> close() async {
    await _enqueue(() async {
      final db = _database;
      if (db == null) return;
      try {
        await db.close();
        _database = null;
      } catch (e, stack) {
        developer.log('API Logger: Failed to close database.', error: e, stackTrace: stack);
      }
    });
  }
}
