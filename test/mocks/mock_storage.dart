import 'package:api_network_logger/api_network_logger.dart';

/// In-memory mock implementation of [LogStorage] for testing logic of
/// [ApiLogger], filters, adapters, and redactions without filesystem or native DB dependencies.
class MockLogStorage implements LogStorage {
  final List<ApiLogEntry> apiLogs = [];
  final List<NavigationLog> navLogs = [];
  final List<SystemTraceLog> systemTraces = [];
  final List<HeatmapEvent> heatmapEvents = [];
  bool isClosed = false;

  @override
  Future<void> init() async {
    isClosed = false;
  }

  @override
  Future<void> insertApiLog(ApiLogEntry entry) async {
    // Simulate real database overwrite (replace on conflict)
    apiLogs.removeWhere((e) => e.id == entry.id);
    apiLogs.add(entry);
  }

  @override
  Future<void> insertNavigationLog(NavigationLog entry) async {
    navLogs.removeWhere((e) => e.id == entry.id);
    navLogs.add(entry);
  }

  @override
  Future<void> insertSystemTrace(SystemTraceLog entry) async {
    systemTraces.removeWhere((e) => e.id == entry.id);
    systemTraces.add(entry);
  }

  @override
  Future<void> insertHeatmapEvent(HeatmapEvent entry) async {
    heatmapEvents.removeWhere((e) => e.id == entry.id);
    heatmapEvents.add(entry);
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
    var filtered = List<ApiLogEntry>.from(apiLogs);

    if (from != null) {
      filtered = filtered.where((e) => e.timestamp.isAfter(from) || e.timestamp.isAtSameMomentAs(from)).toList();
    }
    if (to != null) {
      filtered = filtered.where((e) => e.timestamp.isBefore(to) || e.timestamp.isAtSameMomentAs(to)).toList();
    }
    if (method != null && method.isNotEmpty) {
      filtered = filtered.where((e) => e.method.toLowerCase() == method.toLowerCase()).toList();
    }
    if (statusCodes != null && statusCodes.isNotEmpty) {
      filtered = filtered.where((e) => e.statusCode != null && statusCodes.contains(e.statusCode!)).toList();
    }
    if (minDurationMs != null) {
      filtered = filtered.where((e) => e.durationMs >= minDurationMs).toList();
    }
    if (hasError != null) {
      if (hasError) {
        filtered = filtered.where((e) => e.error != null || (e.statusCode != null && e.statusCode! >= 400)).toList();
      } else {
        filtered = filtered.where((e) => e.error == null && (e.statusCode == null || e.statusCode! < 400)).toList();
      }
    }
    if (searchQuery != null && searchQuery.trim().isNotEmpty) {
      final q = searchQuery.toLowerCase().trim();
      filtered = filtered.where((e) {
        return e.url.toLowerCase().contains(q) ||
            (e.requestBody != null && e.requestBody!.toLowerCase().contains(q)) ||
            (e.responseBody != null && e.responseBody!.toLowerCase().contains(q)) ||
            (e.error != null && e.error!.toLowerCase().contains(q));
      }).toList();
    }

    // Sort newest first
    filtered.sort((a, b) => b.timestamp.compareTo(a.timestamp));

    // Handle pagination offsets
    int skip = offset ?? 0;
    if (skip >= filtered.length) return [];
    
    var slice = filtered.sublist(skip);
    if (limit != null && limit < slice.length) {
      slice = slice.sublist(0, limit);
    }
    return slice;
  }

  @override
  Future<List<NavigationLog>> getNavigationLogs({
    DateTime? from,
    DateTime? to,
    int? limit,
    int? offset,
  }) async {
    var filtered = List<NavigationLog>.from(navLogs);

    if (from != null) {
      filtered = filtered.where((e) => e.timestamp.isAfter(from) || e.timestamp.isAtSameMomentAs(from)).toList();
    }
    if (to != null) {
      filtered = filtered.where((e) => e.timestamp.isBefore(to) || e.timestamp.isAtSameMomentAs(to)).toList();
    }

    filtered.sort((a, b) => b.timestamp.compareTo(a.timestamp));

    int skip = offset ?? 0;
    if (skip >= filtered.length) return [];

    var slice = filtered.sublist(skip);
    if (limit != null && limit < slice.length) {
      slice = slice.sublist(0, limit);
    }
    return slice;
  }

  @override
  Future<List<SystemTraceLog>> getSystemTraces({
    DateTime? from,
    DateTime? to,
    int? limit,
    int? offset,
  }) async {
    var filtered = List<SystemTraceLog>.from(systemTraces);

    if (from != null) {
      filtered = filtered.where((e) => e.timestamp.isAfter(from) || e.timestamp.isAtSameMomentAs(from)).toList();
    }
    if (to != null) {
      filtered = filtered.where((e) => e.timestamp.isBefore(to) || e.timestamp.isAtSameMomentAs(to)).toList();
    }

    filtered.sort((a, b) => b.timestamp.compareTo(a.timestamp));

    int skip = offset ?? 0;
    if (skip >= filtered.length) return [];

    var slice = filtered.sublist(skip);
    if (limit != null && limit < slice.length) {
      slice = slice.sublist(0, limit);
    }
    return slice;
  }

  @override
  Future<List<HeatmapEvent>> getHeatmapEvents({
    String? route,
    DateTime? from,
    DateTime? to,
    int? limit,
    int? offset,
  }) async {
    var filtered = List<HeatmapEvent>.from(heatmapEvents);

    if (route != null && route.isNotEmpty) {
      filtered = filtered.where((e) => e.route == route).toList();
    }
    if (from != null) {
      filtered = filtered.where((e) => e.timestamp.isAfter(from) || e.timestamp.isAtSameMomentAs(from)).toList();
    }
    if (to != null) {
      filtered = filtered.where((e) => e.timestamp.isBefore(to) || e.timestamp.isAtSameMomentAs(to)).toList();
    }

    filtered.sort((a, b) => b.timestamp.compareTo(a.timestamp));

    int skip = offset ?? 0;
    if (skip >= filtered.length) return [];

    var slice = filtered.sublist(skip);
    if (limit != null && limit < slice.length) {
      slice = slice.sublist(0, limit);
    }
    return slice;
  }

  @override
  Future<void> deleteOlderThan(DateTime cutoff) async {
    apiLogs.removeWhere((e) => e.timestamp.isBefore(cutoff));
    navLogs.removeWhere((e) => e.timestamp.isBefore(cutoff));
    systemTraces.removeWhere((e) => e.timestamp.isBefore(cutoff));
    heatmapEvents.removeWhere((e) => e.timestamp.isBefore(cutoff));
  }

  @override
  Future<void> clearAll() async {
    apiLogs.clear();
    navLogs.clear();
    systemTraces.clear();
    heatmapEvents.clear();
  }

  @override
  Future<void> clearHeatmapEvents({DateTime? before, String? route}) async {
    heatmapEvents.removeWhere((e) {
      final matchBefore = before == null || e.timestamp.isBefore(before);
      final matchRoute = route == null || route == 'All' || e.route == route;
      return matchBefore && matchRoute;
    });
  }

  @override
  Future<void> close() async {
    isClosed = true;
  }
}
