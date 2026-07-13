import '../models/api_log_entry.dart';
import '../models/navigation_log.dart';

/// Abstract contract defining the local log persistence layer.
/// This allows the backing database (default: sqflite) to be completely swappable.
abstract class LogStorage {
  /// Initializes the storage engine (e.g. opens database, creates tables).
  Future<void> init();

  /// Inserts a single API log entry into local storage.
  Future<void> insertApiLog(ApiLogEntry entry);

  /// Inserts a navigation/routing event into local storage.
  Future<void> insertNavigationLog(NavigationLog entry);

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

  /// Purges log entries older than the specified cutoff date.
  Future<void> deleteOlderThan(DateTime cutoff);

  /// Drops all tables/records from the log database.
  Future<void> clearAll();

  /// Closes database connections cleanly.
  Future<void> close();
}
