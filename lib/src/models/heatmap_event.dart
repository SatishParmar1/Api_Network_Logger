import 'package:flutter/foundation.dart';

/// Represents a captured pointer-down event for heatmaps (coordinates, screen size, route, and timestamp).
@immutable
class HeatmapEvent {
  /// Unique identifier of the heatmap event.
  final String id;

  /// Absolute X coordinate of the tap.
  final double x;

  /// Absolute Y coordinate of the tap.
  final double y;

  /// The physical screen width at the time of the event.
  final double screenWidth;

  /// The physical screen height at the time of the event.
  final double screenHeight;

  /// The active route/screen name where the tap occurred.
  final String route;

  /// The timestamp of the tap event.
  final DateTime timestamp;

  const HeatmapEvent({
    required this.id,
    required this.x,
    required this.y,
    required this.screenWidth,
    required this.screenHeight,
    required this.route,
    required this.timestamp,
  });

  /// Convert to raw JSON map suitable for exports.
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'x': x,
      'y': y,
      'screenWidth': screenWidth,
      'screenHeight': screenHeight,
      'route': route,
      'timestamp': timestamp.toIso8601String(),
    };
  }

  /// Rebuild instance from standard JSON map.
  factory HeatmapEvent.fromJson(Map<String, dynamic> json) {
    return HeatmapEvent(
      id: json['id'] as String,
      x: (json['x'] as num).toDouble(),
      y: (json['y'] as num).toDouble(),
      screenWidth: (json['screenWidth'] as num).toDouble(),
      screenHeight: (json['screenHeight'] as num).toDouble(),
      route: json['route'] as String,
      timestamp: DateTime.parse(json['timestamp'] as String),
    );
  }

  /// Convert to database map representation.
  Map<String, dynamic> toDbMap() {
    return {
      'id': id,
      'x': x,
      'y': y,
      'screen_width': screenWidth,
      'screen_height': screenHeight,
      'route': route,
      'timestamp': timestamp.toIso8601String(),
    };
  }

  /// Rebuild instance from a database row map.
  factory HeatmapEvent.fromDbMap(Map<String, dynamic> map) {
    return HeatmapEvent(
      id: map['id'] as String,
      x: (map['x'] as num).toDouble(),
      y: (map['y'] as num).toDouble(),
      screenWidth: (map['screen_width'] as num).toDouble(),
      screenHeight: (map['screen_height'] as num).toDouble(),
      route: map['route'] as String,
      timestamp: DateTime.parse(map['timestamp'] as String),
    );
  }
}
