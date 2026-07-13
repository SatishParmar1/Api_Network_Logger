import 'dart:convert';
import 'package:flutter/foundation.dart';

/// Represents an application page routing event.
@immutable
class NavigationLog {
  final String id;
  final String? fromRoute;
  final String toRoute;
  final Map<String, dynamic>? arguments;
  final DateTime timestamp;

  const NavigationLog({
    required this.id,
    this.fromRoute,
    required this.toRoute,
    this.arguments,
    required this.timestamp,
  });

  /// Factory to serialize/deserialize
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'fromRoute': fromRoute,
      'toRoute': toRoute,
      'arguments': arguments,
      'timestamp': timestamp.toIso8601String(),
    };
  }

  factory NavigationLog.fromJson(Map<String, dynamic> json) {
    return NavigationLog(
      id: json['id'] as String,
      fromRoute: json['fromRoute'] as String?,
      toRoute: json['toRoute'] as String,
      arguments: json['arguments'] != null
          ? Map<String, dynamic>.from(json['arguments'] as Map)
          : null,
      timestamp: DateTime.parse(json['timestamp'] as String),
    );
  }

  /// Database-ready serialization
  Map<String, dynamic> toDbMap() {
    return {
      'id': id,
      'from_route': fromRoute,
      'to_route': toRoute,
      'arguments': arguments != null ? jsonEncode(arguments) : null,
      'timestamp': timestamp.toIso8601String(),
    };
  }

  /// Create from DB Row
  factory NavigationLog.fromDbMap(Map<String, dynamic> map) {
    return NavigationLog(
      id: map['id'] as String,
      fromRoute: map['from_route'] as String?,
      toRoute: map['to_route'] as String,
      arguments: map['arguments'] != null
          ? Map<String, dynamic>.from(jsonDecode(map['arguments'] as String) as Map)
          : null,
      timestamp: DateTime.parse(map['timestamp'] as String),
    );
  }
}
