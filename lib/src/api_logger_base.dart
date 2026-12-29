import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;
import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'config/api_logger_config.dart';
import 'models/api_log_entry.dart';
import 'models/navigation_log.dart';
import 'models/system_trace_log.dart';
import 'models/heatmap_event.dart';
import 'security/redactor.dart';
import 'storage/in_memory_log_storage.dart';
import 'storage/log_storage.dart';
import 'storage/sqflite_log_storage.dart';
import 'utils/log_id.dart';

/// The central entry point and singleton hub for the `api_logger_flutter` library.
class ApiLogger {
  // Private constructor
  ApiLogger._privateConstructor();

  /// The shared singleton instance.
  static final ApiLogger instance = ApiLogger._privateConstructor();

  /// Creates a unique ID for a log entry you build yourself.
  ///
  /// Entries with the same ID replace each other, so avoid short or time-based IDs.
  static String newLogId() => generateLogId();

  // Internal state
  bool _isInitialized = false;
  ApiLoggerConfig _config = const ApiLoggerConfig();
  late LogStorage _storage;
  Timer? _cleanupTimer;
  String _currentRoute = '/';

  /// Exposes the current active route/screen name dynamically.
  String get currentRoute => _currentRoute;

  /// Returns whether the logger has been initialized.
  bool get isInitialized => _isInitialized;

  /// Exposes the current active configuration.
  ApiLoggerConfig get config => _config;

  /// Exposes the underlying active storage engine.
  LogStorage get storage => _storage;

  /// Optional navigator key for MaterialApp. The overlay console opens on this
  /// navigator when it is set, and otherwise finds the app's navigator by itself.
  final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

  /// Idempotently initializes the API Logger with custom or default configs.
  /// Consecutive calls will safely re-configure or skip DB re-open to prevent leakage.
  Future<void> init({ApiLoggerConfig? config}) async {
    if (_isInitialized) {
      developer.log('API Logger: Re-init called. Reconfiguring active settings.');
      if (config != null) {
        _config = config;
      }
      return;
    }

    _config = config ?? const ApiLoggerConfig();
    _storage = _config.customStorage ?? SqfliteLogStorage();

    try {
      await _openStorage();
      _isInitialized = true;

      // Run initial purge on startup
      await cleanup();

      // Start periodic auto-cleanup timer
      _startCleanupTimer();

      developer.log('API Logger: Successfully initialized with retention period: ${_config.retentionPeriod}');
    } catch (e, stack) {
      developer.log('API Logger: Safe initialization failure. Operating with zero-impact.', error: e, stackTrace: stack);
      debugPrint('API Logger: Could not open the log storage, so nothing will be logged. $e');
    }
  }

  /// Opens the configured storage. When the default SQLite storage is not available,
  /// logs are kept in memory instead and the developer is told why.
  Future<void> _openStorage() async {
    try {
      await _storage.init();
    } catch (e, stack) {
      if (_config.customStorage != null) rethrow;

      developer.log('API Logger: SQLite is not available.', error: e, stackTrace: stack);
      debugPrint(
        'API Logger: SQLite could not be opened, so logs are kept in memory and are lost when the app closes. '
        'On Windows and Linux, add sqflite_common_ffi and set databaseFactory before init(). $e',
      );
      _storage = InMemoryLogStorage();
      await _storage.init();
    }
  }

  /// Internal handler to periodically purge logs based on the active retention policy.
  void _startCleanupTimer() {
    _cleanupTimer?.cancel();
    
    // Periodically run auto-cleanup once every 12 hours
    _cleanupTimer = Timer.periodic(const Duration(hours: 12), (_) async {
      if (!_isInitialized) return;
      await cleanup();
    });
  }

  /// Logs a captured API log entry into local storage.
  /// Applies sensitive-data redaction and body capture rules prior to storage.
  Future<void> logApi(ApiLogEntry entry) async {
    if (!_isInitialized) return;

    try {
      // Respect body-capture configurations
      String? reqBody = _config.logRequestBody ? entry.requestBody : null;
      String? respBody = _config.logResponseBody ? entry.responseBody : null;

      // If body logging is turned off but we have some diagnostic content (like binary markers), keep it
      if (!_config.logRequestBody && entry.requestBody != null && entry.requestBody!.startsWith('[')) {
        reqBody = entry.requestBody;
      }
      if (!_config.logResponseBody && entry.responseBody != null && entry.responseBody!.startsWith('[')) {
        respBody = entry.responseBody;
      }

      // Rebuild the log entry with body rules applied
      final normalizedEntry = ApiLogEntry(
        id: entry.id,
        method: entry.method,
        url: entry.url,
        requestHeaders: entry.requestHeaders,
        requestBody: reqBody,
        statusCode: entry.statusCode,
        responseHeaders: entry.responseHeaders,
        responseBody: respBody,
        durationMs: entry.durationMs,
        error: entry.error,
        timestamp: entry.timestamp,
        isOffline: entry.isOffline,
        isCompressed: entry.isCompressed,
        deviceContext: entry.deviceContext,
      );

      // Perform pre-storage redaction
      final redactedEntry = Redactor.redact(normalizedEntry, _config);

      // Insert into local storage
      await _storage.insertApiLog(redactedEntry);
    } catch (e, stack) {
      developer.log('API Logger: Failed to write log to database.', error: e, stackTrace: stack);
    }
  }

  /// Dynamically logs an application page routing event.
  /// Extremely useful for tracking user journeys alongside API interactions.
  ///
  /// [arguments] are redacted like request bodies, and objects in them are stored as text.
  Future<void> logNavigation({
    String? fromRoute,
    required String toRoute,
    Map<String, dynamic>? arguments,
  }) async {
    _currentRoute = toRoute;
    if (!_isInitialized || !_config.logNavigationEvents) return;

    try {
      final navEntry = NavigationLog(
        id: generateLogId(),
        fromRoute: fromRoute != null ? Redactor.redactUrl(fromRoute, _config) : null,
        toRoute: Redactor.redactUrl(toRoute, _config),
        arguments: arguments != null ? Redactor.redactMap(arguments, _config) : null,
        timestamp: DateTime.now(),
      );

      await _storage.insertNavigationLog(navEntry);
    } catch (e, stack) {
      developer.log('API Logger: Failed to store routing event.', error: e, stackTrace: stack);
    }
  }

  /// Helper to manually log simulated offline states or connectivity changes.
  Future<void> logOfflineEvent(bool isOffline) async {
    if (!_isInitialized || !_config.logOfflineEvents) return;

    try {
      final offlineLog = ApiLogEntry.create(
        id: generateLogId(),
        method: 'CONNECTIVITY',
        url: 'offline://network_state',
        requestHeaders: const {},
        requestBody: null,
        statusCode: null,
        responseHeaders: null,
        responseBody: '{"connection": "${isOffline ? 'OFFLINE' : 'ONLINE'}"}',
        durationMs: 0,
        error: isOffline ? 'No internet connection detected' : null,
        timestamp: DateTime.now(),
        isOffline: isOffline,
        enableCompression: false,
      );

      await logApi(offlineLog);
    } catch (e, stack) {
      developer.log('API Logger: Failed to record connectivity change event.', error: e, stackTrace: stack);
    }
  }

  /// Queries all API log records from the database with fully optimized parameters.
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
    if (!_isInitialized) return [];
    return _storage.getApiLogs(
      from: from,
      to: to,
      limit: limit,
      offset: offset,
      method: method,
      statusCodes: statusCodes,
      searchQuery: searchQuery,
      minDurationMs: minDurationMs,
      hasError: hasError,
    );
  }

  /// Queries navigation route records from storage.
  Future<List<NavigationLog>> getNavigationLogs({
    DateTime? from,
    DateTime? to,
    int? limit,
    int? offset,
  }) async {
    if (!_isInitialized) return [];
    return _storage.getNavigationLogs(
      from: from,
      to: to,
      limit: limit,
      offset: offset,
    );
  }

  /// Records a system telemetry trace event in the local database.
  ///
  /// [data] is redacted like request bodies, and objects in it are stored as text.
  Future<void> logSystemTrace(String eventType, Map<String, dynamic> data) async {
    if (!_isInitialized) return;

    try {
      final log = SystemTraceLog(
        id: generateLogId(),
        eventType: eventType,
        data: Redactor.redactMap(data, _config),
        timestamp: DateTime.now(),
      );
      await _storage.insertSystemTrace(log);
    } catch (e, stack) {
      developer.log('API Logger: Failed to store system trace.', error: e, stackTrace: stack);
    }
  }

  /// Queries recorded system traces from local storage.
  Future<List<SystemTraceLog>> getSystemTraces({
    DateTime? from,
    DateTime? to,
    int? limit,
    int? offset,
  }) async {
    if (!_isInitialized) return [];
    return _storage.getSystemTraces(
      from: from,
      to: to,
      limit: limit,
      offset: offset,
    );
  }

  /// Records a user tap coordinate event (heatmap point) in local storage.
  Future<void> logHeatmapEvent({
    required double x,
    required double y,
    required double screenWidth,
    required double screenHeight,
    required String route,
    required DateTime timestamp,
  }) async {
    if (!_isInitialized) return;

    try {
      final log = HeatmapEvent(
        id: generateLogId(),
        x: x,
        y: y,
        screenWidth: screenWidth,
        screenHeight: screenHeight,
        route: Redactor.redactUrl(route, _config),
        timestamp: timestamp,
      );
      await _storage.insertHeatmapEvent(log);
    } catch (e, stack) {
      developer.log('API Logger: Failed to store heatmap event.', error: e, stackTrace: stack);
    }
  }

  /// Queries recorded user heatmap events from local storage.
  Future<List<HeatmapEvent>> getHeatmapEvents({
    String? route,
    DateTime? from,
    DateTime? to,
    int? limit,
    int? offset,
  }) async {
    if (!_isInitialized) return [];
    return _storage.getHeatmapEvents(
      route: route,
      from: from,
      to: to,
      limit: limit,
      offset: offset,
    );
  }

  /// Targeted clearing of heatmap event logs filtered by date and/or route name.
  Future<void> clearHeatmapEvents({
    DateTime? before,
    String? route,
  }) async {
    if (!_isInitialized) return;
    await _storage.clearHeatmapEvents(before: before, route: route);
  }

  /// Retrieves an aggregated chronological breadcrumb trail of the last [limit] events
  /// (API logs, navigation route changes, and system traces).
  Future<List<Map<String, dynamic>>> getBreadcrumbTrail({int limit = 15}) async {
    if (!_isInitialized) return [];

    final apis = await getApiLogs(limit: limit);
    final navs = await getNavigationLogs(limit: limit);
    final traces = await getSystemTraces(limit: limit);

    final trail = <Map<String, dynamic>>[];

    for (final api in apis) {
      trail.add({
        'timestamp': api.timestamp,
        'type': 'API',
        'title': '${api.method} ${api.url}',
        'subtitle': 'Status: ${api.statusCode ?? "ERR"} • Latency: ${api.durationMs}ms',
      });
    }

    for (final nav in navs) {
      trail.add({
        'timestamp': nav.timestamp,
        'type': 'NAV',
        'title': 'Navigation to: ${nav.toRoute}',
        'subtitle': 'From: ${nav.fromRoute ?? "Initial Launch"}',
      });
    }

    for (final trace in traces) {
      trail.add({
        'timestamp': trace.timestamp,
        'type': 'SYSTEM',
        'title': 'System Trace: ${trace.eventType.toUpperCase()}',
        'subtitle': trace.eventType == 'error_crash' ? 'App crashed or error caught.' : 'System initialization.',
      });
    }

    // Sort by timestamp newest first
    trail.sort((a, b) => (b['timestamp'] as DateTime).compareTo(a['timestamp'] as DateTime));

    if (trail.length > limit) {
      return trail.sublist(0, limit);
    }
    return trail;
  }

  /// Triggers a manual purge of all logs older than the active retention cutoff.
  Future<void> cleanup() async {
    if (!_isInitialized) return;
    try {
      final cutoff = DateTime.now().subtract(_config.retentionPeriod);
      await _storage.deleteOlderThan(cutoff);
    } catch (e, stack) {
      developer.log('API Logger: Manual retention cleanup failed.', error: e, stackTrace: stack);
    }
  }

  /// Clears every API and navigation entry in local storage.
  Future<void> clearAll() async {
    if (!_isInitialized) return;
    await _storage.clearAll();
  }

  /// Cancels all active periodic timers and closes open storage instances.
  Future<void> dispose() async {
    _cleanupTimer?.cancel();
    _cleanupTimer = null;
    if (_isInitialized) {
      await _storage.close();
      _isInitialized = false;
    }
  }

  /// Exports local API logs captured within the specified date range to the configured remote endpoint.
  /// If the range has zero logs, skips the network call entirely and returns false.
  /// If [exportEndpoint] isn't configured, throws an [ApiLoggerExportException].
  /// Retains the local logs intact if exporting fails so they aren't lost.
  Future<bool> exportLogs({required DateTime from, required DateTime to}) async {
    if (!_isInitialized) {
      throw ApiLoggerExportException('API Logger is not initialized.');
    }

    final endpoint = _config.exportEndpoint;
    if (endpoint == null || endpoint.trim().isEmpty) {
      throw ApiLoggerExportException('Export endpoint is not configured in ApiLoggerConfig.');
    }

    // Query logs in the specified range
    final logs = await getApiLogs(from: from, to: to);
    if (logs.isEmpty) {
      developer.log('API Logger: Skip export. Zero logs in range.');
      return false;
    }

    try {
      final payload = jsonEncode(logs.map((e) => e.toJson()).toList());
      
      final headers = <String, String>{
        'Content-Type': 'application/json',
        ...?_config.exportHeaders,
      };

      final response = await http.post(
        Uri.parse(endpoint),
        headers: headers,
        body: payload,
      );

      if (response.statusCode >= 200 && response.statusCode < 300) {
        developer.log('API Logger: Successfully exported ${logs.length} logs to remote endpoint.');
        return true;
      } else {
        throw ApiLoggerExportException(
          'Remote server rejected logs export.',
          statusCode: response.statusCode,
          originalError: response.body,
        );
      }
    } catch (e, stack) {
      developer.log('API Logger: Export failed. Retaining local logs.', error: e, stackTrace: stack);
      if (e is ApiLoggerExportException) {
        rethrow;
      }
      throw ApiLoggerExportException(
        'Log export failed due to a transport or network error.',
        originalError: e,
      );
    }
  }
}

/// Custom Exception thrown when log exporting fails.
class ApiLoggerExportException implements Exception {
  final String message;
  final int? statusCode;
  final dynamic originalError;

  ApiLoggerExportException(this.message, {this.statusCode, this.originalError});

  @override
  String toString() {
    if (statusCode != null) {
      return 'ApiLoggerExportException: $message (HTTP Status: $statusCode, Detail: $originalError)';
    }
    return 'ApiLoggerExportException: $message (Error: $originalError)';
  }
}
