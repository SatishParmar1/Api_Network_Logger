import '../models/api_log_entry.dart';
import '../models/navigation_log.dart';
import '../models/system_trace_log.dart';
import '../models/heatmap_event.dart';

/// Abstract contract defining the local log persistence layer.
/// This allows the backing database (default: sqflite) to be completely swappable.
abstract class LogStorage {
  /// Initializes the storage engine (e.g. opens database, creates tables).
  Future<void> init();

  /// Inserts a single API log entry into local storage.
  ///
  /// If an entry with the same ID exists, it must be replaced: a response that stays
  /// open for a while is stored once early and again when it is complete.
  Future<void> insertApiLog(ApiLogEntry entry);

  /// Inserts a navigation/routing event into local storage.
  Future<void> insertNavigationLog(NavigationLog entry);

  /// Inserts a system/device telemetry event into local storage.
  Future<void> insertSystemTrace(SystemTraceLog entry);

  /// Inserts a user tap/pointer down event for heatmaps into local storage.
  Future<void> insertHeatmapEvent(HeatmapEvent entry);

  /// Retrieves filtered and paginated API logs.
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
  });

  /// Retrieves paginated navigation/routing logs.
  Future<List<NavigationLog>> getNavigationLogs({
    DateTime? from,
    DateTime? to,
    int? limit,
    int? offset,
  });

  /// Retrieves paginated system trace logs.
  Future<List<SystemTraceLog>> getSystemTraces({
    DateTime? from,
    DateTime? to,
    int? limit,
    int? offset,
  });

  /// Retrieves paginated heatmap events, with an optional route filter.
  Future<List<HeatmapEvent>> getHeatmapEvents({
    String? route,
    DateTime? from,
    DateTime? to,
    int? limit,
    int? offset,
  });

  /// Targeted clearing of heatmap event logs filtered by date and/or route name.
  Future<void> clearHeatmapEvents({
    DateTime? before,
    String? route,
  });

  /// Purges log entries older than the specified cutoff date.
  Future<void> deleteOlderThan(DateTime cutoff);

  /// Drops all tables/records from the log database.
  Future<void> clearAll();

  /// Closes database connections cleanly.
  Future<void> close();
}
