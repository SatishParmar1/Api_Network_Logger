import 'package:api_logger_flutter/api_logger_flutter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'mocks/mock_storage.dart';

void main() {
  group('Log Storage & Retrieval Query Filter Tests', () {
    late MockLogStorage storage;

    setUp(() async {
      storage = MockLogStorage();
      await storage.init();
    });

    test('Inserting and fetching basic log entries works', () async {
      final entry = ApiLogEntry.create(
        id: 'id1',
        method: 'GET',
        url: 'https://api.com/v1',
        requestHeaders: const {},
        requestBody: null,
        statusCode: 200,
        responseHeaders: null,
        responseBody: '{"success": true}',
        durationMs: 50,
        error: null,
        timestamp: DateTime(2026, 7, 10, 12, 0, 0),
      );

      await storage.insertApiLog(entry);

      final results = await storage.getApiLogs();
      expect(results.length, 1);
      expect(results.first.id, 'id1');
      expect(results.first.method, 'GET');
      expect(results.first.statusCode, 200);
    });

    test('Querying by date range works correctly', () async {
      final now = DateTime(2026, 7, 13, 12, 0, 0);
      final logOld = ApiLogEntry(id: 'old', method: 'GET', url: 'u', requestHeaders: const {}, timestamp: now.subtract(const Duration(days: 5)), durationMs: 1);
      final logNew = ApiLogEntry(id: 'new', method: 'GET', url: 'u', requestHeaders: const {}, timestamp: now.subtract(const Duration(hours: 1)), durationMs: 1);

      await storage.insertApiLog(logOld);
      await storage.insertApiLog(logNew);

      // Date range query matching ONLY the new log
      final results1 = await storage.getApiLogs(
        from: now.subtract(const Duration(days: 1)),
        to: now,
      );
      expect(results1.length, 1);
      expect(results1.first.id, 'new');

      // Date range query matching NO logs returns empty list, never null/crash
      final resultsEmpty = await storage.getApiLogs(
        from: now.subtract(const Duration(days: 10)),
        to: now.subtract(const Duration(days: 6)),
      );
      expect(resultsEmpty, isEmpty);
      expect(resultsEmpty, isA<List<ApiLogEntry>>());
    });

    test('Filter on method and status codes is exact', () async {
      final logGet = ApiLogEntry(id: 'g1', method: 'GET', url: 'u', requestHeaders: const {}, timestamp: DateTime.now(), statusCode: 200, durationMs: 1);
      final logPost = ApiLogEntry(id: 'p1', method: 'POST', url: 'u', requestHeaders: const {}, timestamp: DateTime.now(), statusCode: 404, durationMs: 1);

      await storage.insertApiLog(logGet);
      await storage.insertApiLog(logPost);

      // Filter GET only
      final gets = await storage.getApiLogs(method: 'GET');
      expect(gets.length, 1);
      expect(gets.first.id, 'g1');

      // Filter 404 status codes only
      final errors = await storage.getApiLogs(statusCodes: [404]);
      expect(errors.length, 1);
      expect(errors.first.id, 'p1');
    });

    test('Filter on searchQuery scans URL and body contents', () async {
      final log1 = ApiLogEntry(id: '1', method: 'GET', url: 'https://test.com/payments', requestHeaders: const {}, timestamp: DateTime.now(), durationMs: 1);
      final log2 = ApiLogEntry(id: '2', method: 'GET', url: 'https://test.com/users', requestHeaders: const {}, requestBody: '{"card_brand": "visa"}', timestamp: DateTime.now(), durationMs: 1);

      await storage.insertApiLog(log1);
      await storage.insertApiLog(log2);

      final searchPayments = await storage.getApiLogs(searchQuery: 'payments');
      expect(searchPayments.length, 1);
      expect(searchPayments.first.id, '1');

      final searchVisa = await storage.getApiLogs(searchQuery: 'visa');
      expect(searchVisa.length, 1);
      expect(searchVisa.first.id, '2');
    });

    test('DeleteOlderThan purges old entries successfully at precise boundaries', () async {
      final cutoff = DateTime(2026, 7, 10, 12, 0, 0);

      final old = ApiLogEntry(id: 'old', method: 'GET', url: 'u', requestHeaders: const {}, timestamp: cutoff.subtract(const Duration(seconds: 1)), durationMs: 1);
      final border = ApiLogEntry(id: 'border', method: 'GET', url: 'u', requestHeaders: const {}, timestamp: cutoff, durationMs: 1);
      final recent = ApiLogEntry(id: 'recent', method: 'GET', url: 'u', requestHeaders: const {}, timestamp: cutoff.add(const Duration(seconds: 1)), durationMs: 1);

      await storage.insertApiLog(old);
      await storage.insertApiLog(border);
      await storage.insertApiLog(recent);

      await storage.deleteOlderThan(cutoff);

      final remaining = await storage.getApiLogs();
      expect(remaining.length, 2);
      expect(remaining.any((e) => e.id == 'old'), isFalse);
      expect(remaining.any((e) => e.id == 'border'), isTrue);
      expect(remaining.any((e) => e.id == 'recent'), isTrue);
    });
  });
}
