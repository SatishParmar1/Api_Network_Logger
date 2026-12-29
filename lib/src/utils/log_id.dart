import 'dart:math';

final Random _random = _createRandom();

Random _createRandom() {
  try {
    return Random.secure();
  } catch (_) {
    // Some platforms have no secure source. Uniqueness is all that is needed here.
    return Random();
  }
}

/// Generates a random (version 4) UUID for a log record.
///
/// Record IDs are primary keys and a repeated ID replaces the older record, so
/// short or time-based values such as `UniqueKey().toString()` (only 20 bits)
/// or `microsecondsSinceEpoch` silently lose logs.
String generateLogId() {
  final bytes = List<int>.generate(16, (_) => _random.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40; // version 4
  bytes[8] = (bytes[8] & 0x3f) | 0x80; // RFC 4122 variant

  final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-'
      '${hex.substring(16, 20)}-${hex.substring(20)}';
}
