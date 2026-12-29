/// Converts any value into something `jsonEncode` accepts.
///
/// Route arguments and telemetry often hold model objects, enums or dates.
/// Encoding those directly throws, which used to drop the whole log record.
dynamic toJsonSafe(dynamic value, [int depth = 0]) {
  if (value == null || value is String || value is bool || value is int) return value;
  if (value is double) return value.isFinite ? value : value.toString();
  if (value is DateTime) return value.toIso8601String();
  if (value is Enum) return value.name;

  // Guards against objects that contain themselves.
  if (depth >= 20) return '[Nested too deeply]';

  if (value is Map) {
    return toJsonSafeMap(value, depth);
  }
  if (value is Iterable) {
    return value.map((item) => toJsonSafe(item, depth + 1)).toList();
  }

  try {
    return value.toString();
  } catch (_) {
    return '[Unprintable ${value.runtimeType}]';
  }
}

/// Map variant of [toJsonSafe] that also turns every key into a string.
Map<String, dynamic> toJsonSafeMap(Map<dynamic, dynamic> map, [int depth = 0]) {
  return {
    for (final entry in map.entries) entry.key.toString(): toJsonSafe(entry.value, depth + 1),
  };
}
