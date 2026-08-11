import 'dart:convert';
import 'package:flutter/foundation.dart';

/// Represents a captured system or device telemetry event (e.g., startup context, crash, memory spikes).
@immutable
class SystemTraceLog {
  /// The unique identifier of the log entry.
  final String id;

  /// The type of trace event (e.g., 'init', 'error_crash', 'custom').
  final String eventType;

  /// Map of captured system/device telemetry payload.
  final Map<String, dynamic> data;

  /// The exact timestamp when this trace was captured.
  final DateTime timestamp;

  const SystemTraceLog({
    required this.id,
    required this.eventType,
    required this.data,
    required this.timestamp,
  });

  /// Convert to raw JSON map suitable for exports.
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'eventType': eventType,
      'data': data,
      'timestamp': timestamp.toIso8601String(),
    };
  }

  /// Rebuild instance from standard JSON map.
  factory SystemTraceLog.fromJson(Map<String, dynamic> json) {
    return SystemTraceLog(
      id: json['id'] as String,
      eventType: json['eventType'] as String,
      data: Map<String, dynamic>.from(json['data'] as Map),
      timestamp: DateTime.parse(json['timestamp'] as String),
    );
  }

  /// Convert to database map representation.
  Map<String, dynamic> toDbMap() {
    return {
      'id': id,
      'event_type': eventType,
      'data': jsonEncode(data),
      'timestamp': timestamp.toIso8601String(),
    };
  }

  /// Rebuild instance from a database row map.
  factory SystemTraceLog.fromDbMap(Map<String, dynamic> map) {
    return SystemTraceLog(
      id: map['id'] as String,
      eventType: map['event_type'] as String,
      data: Map<String, dynamic>.from(
        jsonDecode(map['data'] as String) as Map,
      ),
      timestamp: DateTime.parse(map['timestamp'] as String),
    );
  }
}
