import '../models/api_log_entry.dart';
import '../models/navigation_log.dart';
import '../models/system_trace_log.dart';
import '../models/heatmap_event.dart';
import '../utils/log_search.dart';
import 'log_storage.dart';

/// [LogStorage] that keeps logs in memory only. They are gone when the app closes.
///
/// Used automatically where the SQLite storage cannot open, such as on web, or on
/// Windows and Linux without `sqflite_common_ffi`. Also handy in tests.
class InMemoryLogStorage implements LogStorage {
  /// The most records kept of each type. The oldest ones are dropped first.
  final int maxEntriesPerType;

  final List<ApiLogEntry> _apiLogs = [];
  final List<NavigationLog> _navigationLogs = [];
  final List<SystemTraceLog> _systemTraces = [];
  final List<HeatmapEvent> _heatmapEvents = [];

  InMemoryLogStorage({this.maxEntriesPerType = 1000});

  @override
  Future<void> init() async {}

  @override
  Future<void> insertApiLog(ApiLogEntry entry) async {
    _apiLogs.removeWhere((e) => e.id == entry.id);
    _add(_apiLogs, entry);
  }

  @override
  Future<void> insertNavigationLog(NavigationLog entry) async => _add(_navigationLogs, entry);

  @override
  Future<void> insertSystemTrace(SystemTraceLog entry) async => _add(_systemTraces, entry);

  @override
  Future<void> insertHeatmapEvent(HeatmapEvent entry) async => _add(_heatmapEvents, entry);

  void _add<T>(List<T> list, T entry) {
    list.add(entry);
    if (list.length > maxEntriesPerType) {
      list.removeRange(0, list.length - maxEntriesPerType);
    }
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
    final query = searchQuery?.trim().toLowerCase() ?? '';

    return _page(
      _apiLogs.where((e) {
        if (method != null && method.isNotEmpty && e.method.toUpperCase() != method.toUpperCase()) return false;
        if (statusCodes != null && statusCodes.isNotEmpty && !statusCodes.contains(e.statusCode)) return false;
        if (minDurationMs != null && e.durationMs < minDurationMs) return false;
        if (hasError != null && hasError != (e.error != null || (e.statusCode ?? 0) >= 400)) return false;
        return query.isEmpty || entryContains(e, query);
      }),
      (e) => e.timestamp,
      from: from,
      to: to,
      limit: limit,
      offset: offset,
    );
  }

  @override
  Future<List<NavigationLog>> getNavigationLogs({DateTime? from, DateTime? to, int? limit, int? offset}) async {
    return _page(_navigationLogs, (e) => e.timestamp, from: from, to: to, limit: limit, offset: offset);
  }

  @override
  Future<List<SystemTraceLog>> getSystemTraces({DateTime? from, DateTime? to, int? limit, int? offset}) async {
    return _page(_systemTraces, (e) => e.timestamp, from: from, to: to, limit: limit, offset: offset);
  }

  @override
  Future<List<HeatmapEvent>> getHeatmapEvents({
    String? route,
    DateTime? from,
    DateTime? to,
    int? limit,
    int? offset,
  }) async {
    return _page(
      _heatmapEvents.where((e) => route == null || route.isEmpty || e.route == route),
      (e) => e.timestamp,
      from: from,
      to: to,
      limit: limit,
      offset: offset,
    );
  }

  /// Applies the date range, sorts newest first and cuts out one page.
  List<T> _page<T>(
    Iterable<T> entries,
    DateTime Function(T) timestampOf, {
    DateTime? from,
    DateTime? to,
    int? limit,
    int? offset,
  }) {
    final result = entries.where((e) {
      final timestamp = timestampOf(e);
      return (from == null || !timestamp.isBefore(from)) && (to == null || !timestamp.isAfter(to));
    }).toList()
      ..sort((a, b) => timestampOf(b).compareTo(timestampOf(a)));

    final skipped = result.skip(offset ?? 0);
    return (limit == null ? skipped : skipped.take(limit)).toList();
  }

  @override
  Future<void> clearHeatmapEvents({DateTime? before, String? route}) async {
    _heatmapEvents.removeWhere((e) {
      return (before == null || e.timestamp.isBefore(before)) && (route == null || route == 'All' || e.route == route);
    });
  }

  @override
  Future<void> deleteOlderThan(DateTime cutoff) async {
    _apiLogs.removeWhere((e) => e.timestamp.isBefore(cutoff));
    _navigationLogs.removeWhere((e) => e.timestamp.isBefore(cutoff));
    _systemTraces.removeWhere((e) => e.timestamp.isBefore(cutoff));
    _heatmapEvents.removeWhere((e) => e.timestamp.isBefore(cutoff));
  }

  @override
  Future<void> clearAll() async {
    _apiLogs.clear();
    _navigationLogs.clear();
    _systemTraces.clear();
    _heatmapEvents.clear();
  }

  @override
  Future<void> close() async {}
}
