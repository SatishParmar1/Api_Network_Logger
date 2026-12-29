import 'dart:io';
import 'package:api_network_logger/api_network_logger.dart';
import 'package:api_network_logger/src/storage/sqflite_log_storage.dart';
import 'package:api_network_logger/src/utils/status_codes.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart' show databaseFactoryFfi, sqfliteFfiInit;

/// Runs against a real SQLite database file, not a mock.
void main() {
  late Directory folder;
  late String path;
  late SqfliteLogStorage storage;
  final start = DateTime(2026, 7, 1, 12);

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    folder = await Directory.systemTemp.createTemp('api_logger_test');
    path = '${folder.path}${Platform.pathSeparator}logs.db';
    storage = SqfliteLogStorage(databasePath: path);
    await storage.init();
  });

  tearDown(() async {
    await storage.close();
    await folder.delete(recursive: true);
  });

  ApiLogEntry entry(int i, {String? body, int? status = 200, String? error, String? url}) {
    return ApiLogEntry.create(
      id: 'id-$i',
      method: 'GET',
      url: url ?? 'https://a.com/$i',
      requestHeaders: const {'accept': 'json'},
      requestBody: null,
      statusCode: status,
      responseHeaders: const {'x': 'y'},
      responseBody: body,
      durationMs: i,
      error: error,
      timestamp: start.add(Duration(minutes: i)),
    );
  }

  Future<List<String>> ids({String? search, int? limit, int? offset, List<int>? statusCodes}) async {
    final logs = await storage.getApiLogs(searchQuery: search, limit: limit, offset: offset, statusCodes: statusCodes);
    return logs.map((e) => e.id).toList();
  }

  test('compressed and plain entries are read back unchanged', () async {
    final big = 'नमस्ते big body ${'x' * 20000}';
    await storage.insertApiLog(entry(1, body: '{"a":1}'));
    await storage.insertApiLog(entry(2, body: big));

    final logs = await storage.getApiLogs();
    expect(logs.map((e) => e.isCompressed), [true, false]);
    expect(logs.first.responseBody, big);
    expect(logs.last.responseBody, '{"a":1}');
  });

  test('search finds text inside compressed bodies', () async {
    await storage.insertApiLog(entry(1, body: 'needle ${'x' * 20000}'));
    await storage.insertApiLog(entry(2, body: 'other ${'x' * 20000}'));
    await storage.insertApiLog(entry(3, body: 'a small NEEDLE'));
    await storage.insertApiLog(entry(4, body: 'nothing here'));
    await storage.insertApiLog(entry(5, url: 'https://a.com/needle'));
    await storage.insertApiLog(entry(6, status: null, error: 'needle failed'));

    expect(await ids(search: ' Needle '), ['id-6', 'id-5', 'id-3', 'id-1']);
  });

  test('search pages count matches only, across many rows', () async {
    for (var i = 0; i < 240; i++) {
      // Every third entry matches, and all bodies are compressed
      await storage.insertApiLog(entry(i, body: '${i % 3 == 0 ? 'needle' : 'other'} ${'x' * 11000}'));
    }
    final all = await ids(search: 'needle');
    expect(all.length, 80);
    expect(all.first, 'id-237');

    final paged = <String>[];
    for (var offset = 0;; offset += 30) {
      final page = await ids(search: 'needle', limit: 30, offset: offset);
      paged.addAll(page);
      if (page.length < 30) break;
    }
    expect(paged, all);
    expect(await ids(search: 'needle', limit: 5, offset: 80), isEmpty);
  });

  test('% and _ in a search are normal characters', () async {
    await storage.insertApiLog(entry(1, body: 'user_id'));
    await storage.insertApiLog(entry(2, body: 'userXid'));
    await storage.insertApiLog(entry(3, body: '50% off'));
    await storage.insertApiLog(entry(4, body: r'C:\temp'));

    expect(await ids(search: 'user_id'), ['id-1']);
    expect(await ids(search: '%'), ['id-3']);
    expect(await ids(search: r':\t'), ['id-4']);
  });

  test('a full status class can be filtered', () async {
    const codes = [200, 206, 304, 404, 422, 429, 500, 599];
    for (var i = 0; i < codes.length; i++) {
      await storage.insertApiLog(entry(i, status: codes[i]));
    }
    expect(await ids(statusCodes: statusCodesInClass(4)), ['id-5', 'id-4', 'id-3']);
    expect(await ids(statusCodes: statusCodesInClass(5)), ['id-7', 'id-6']);
    expect(await ids(statusCodes: statusCodesInClass(3)), ['id-2']);
  });

  test('all record types survive closing and reopening', () async {
    await storage.insertNavigationLog(NavigationLog(id: 'n', toRoute: '/a', arguments: const {'k': 1}, timestamp: start));
    await storage.insertSystemTrace(SystemTraceLog(id: 's', eventType: 'init', data: const {'k': [1]}, timestamp: start));
    await storage.insertHeatmapEvent(
      HeatmapEvent(id: 'h', x: 1, y: 2, screenWidth: 3, screenHeight: 4, route: '/a', timestamp: start),
    );
    await storage.close();
    await storage.init();

    expect((await storage.getNavigationLogs()).single.arguments, {'k': 1});
    expect((await storage.getSystemTraces()).single.data, {'k': [1]});
    expect((await storage.getHeatmapEvents(route: '/a')).single.y, 2);

    await storage.deleteOlderThan(start.add(const Duration(seconds: 1)));
    expect(await storage.getNavigationLogs(), isEmpty);
    expect(await storage.getSystemTraces(), isEmpty);
    expect(await storage.getHeatmapEvents(), isEmpty);
  });

  test('a version 1 database is upgraded without losing logs', () async {
    final oldPath = '${folder.path}${Platform.pathSeparator}v1.db';
    final old = await openDatabase(oldPath, version: 1, onCreate: (db, _) async {
      await db.execute('''
        CREATE TABLE api_logs (id TEXT PRIMARY KEY, method TEXT NOT NULL, url TEXT NOT NULL, request_headers TEXT NOT NULL,
          request_body BLOB, status_code INTEGER, response_headers TEXT, response_body BLOB, duration_ms INTEGER NOT NULL,
          error TEXT, timestamp TEXT NOT NULL, is_offline INTEGER NOT NULL DEFAULT 0,
          is_compressed INTEGER NOT NULL DEFAULT 0, device_context TEXT)
      ''');
      await db.execute(
        'CREATE TABLE navigation_logs (id TEXT PRIMARY KEY, from_route TEXT, to_route TEXT NOT NULL, arguments TEXT, timestamp TEXT NOT NULL)',
      );
    });
    await old.insert('api_logs', entry(1, body: 'kept').toDbMap());
    await old.close();

    final upgraded = SqfliteLogStorage(databasePath: oldPath);
    await upgraded.init();
    addTearDown(upgraded.close);

    expect((await upgraded.getApiLogs()).single.responseBody, 'kept');
    await upgraded.insertSystemTrace(SystemTraceLog(id: 's', eventType: 'init', data: const {}, timestamp: start));
    expect(await upgraded.getSystemTraces(), hasLength(1));
    expect(await upgraded.getHeatmapEvents(), isEmpty);
  });

  test('memory storage gives the same answers as SQLite', () async {
    final memory = InMemoryLogStorage();
    for (var i = 0; i < 30; i++) {
      final log = entry(
        i,
        status: i % 7 == 0 ? null : 200 + (i % 4) * 100,
        error: i % 7 == 0 ? 'boom' : null,
        body: i.isEven ? 'even ${'x' * 12000}' : 'odd',
      );
      await storage.insertApiLog(log);
      await memory.insertApiLog(log);
    }

    for (final hasError in [null, true, false]) {
      for (final search in [null, 'even', 'boom', '/1']) {
        for (final codes in [null, statusCodesInClass(4)]) {
          for (final page in [[null, null], [4, null], [4, 3], [100, 25]]) {
            Future<List<String>> run(LogStorage s) async => (await s.getApiLogs(
                  hasError: hasError,
                  searchQuery: search,
                  statusCodes: codes,
                  limit: page[0],
                  offset: page[1],
                  minDurationMs: 2,
                  from: start.add(const Duration(minutes: 1)),
                  to: start.add(const Duration(minutes: 28)),
                ))
                    .map((e) => e.id)
                    .toList();
            expect(await run(memory), await run(storage), reason: 'hasError=$hasError search=$search codes=${codes != null} page=$page');
          }
        }
      }
    }
  });

  test('memory storage drops the oldest entries when it is full', () async {
    final memory = InMemoryLogStorage(maxEntriesPerType: 3);
    for (var i = 0; i < 5; i++) {
      await memory.insertApiLog(entry(i));
    }
    expect((await memory.getApiLogs()).map((e) => e.id), ['id-4', 'id-3', 'id-2']);
  });
}
