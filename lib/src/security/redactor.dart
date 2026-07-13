import 'dart:convert';
import '../config/api_logger_config.dart';
import '../models/api_log_entry.dart';

/// Security engine that strips PII, authorization details, passwords,
/// and credentials from requests and responses prior to local storage.
class Redactor {
  /// Redacts sensitive information from an [ApiLogEntry] according to the [ApiLoggerConfig].
  /// This executes on-device and pre-storage so that plaintext secrets never touch disk.
  static ApiLogEntry redact(ApiLogEntry entry, ApiLoggerConfig config) {
    // 1. Redact Request Headers
    final redactedReqHeaders = _redactHeaders(entry.requestHeaders, config.redactedHeaders);

    // 2. Redact Response Headers
    final redactedRespHeaders = entry.responseHeaders != null
        ? _redactHeaders(entry.responseHeaders!, config.redactedHeaders)
        : null;

    // 3. Redact Request Body
    final redactedReqBody = _redactBody(entry.requestBody, config.redactedFields);

    // 4. Redact Response Body
    final redactedRespBody = _redactBody(entry.responseBody, config.redactedFields);

    return ApiLogEntry(
      id: entry.id,
      method: entry.method,
      url: entry.url,
      requestHeaders: redactedReqHeaders,
      requestBody: redactedReqBody,
      statusCode: entry.statusCode,
      responseHeaders: redactedRespHeaders,
      responseBody: redactedRespBody,
      durationMs: entry.durationMs,
      error: entry.error,
      timestamp: entry.timestamp,
      isOffline: entry.isOffline,
      isCompressed: entry.isCompressed,
      deviceContext: entry.deviceContext,
    );
  }

  /// Case-insensitive header redaction.
  static Map<String, String> _redactHeaders(Map<String, String> headers, List<String> redactedHeaders) {
    if (headers.isEmpty) return headers;

    final result = <String, String>{};
    final redactedKeysLower = redactedHeaders.map((h) => h.toLowerCase()).toSet();

    for (final entry in headers.entries) {
      if (redactedKeysLower.contains(entry.key.toLowerCase())) {
        result[entry.key] = '[REDACTED]';
      } else {
        result[entry.key] = entry.value;
      }
    }

    return result;
  }

  /// Parses and recursively scrubs sensitive values from structured JSON bodies.
  static String? _redactBody(String? body, List<String> redactedFields) {
    if (body == null || body.isEmpty) return body;
    if (body.startsWith('[Binary Content:') || body.startsWith('[Multipart') || body.startsWith('[FormData')) {
      return body; // Non-JSON binary descriptions, skip parsing
    }

    try {
      final decoded = jsonDecode(body);
      final fieldsLower = redactedFields.map((f) => f.toLowerCase()).toSet();
      final redactedDecoded = _recursivelyRedact(decoded, fieldsLower);
      return jsonEncode(redactedDecoded);
    } catch (_) {
      // If it is not a valid JSON (plain-text, HTML, binary etc.), return as is
      return body;
    }
  }

  /// Recursively walks JSON structures to scrub matching keys.
  static dynamic _recursivelyRedact(dynamic value, Set<String> redactedFields) {
    if (value is Map) {
      final result = <String, dynamic>{};
      for (final entry in value.entries) {
        final key = entry.key.toString();
        if (redactedFields.contains(key.toLowerCase())) {
          result[key] = '[REDACTED]';
        } else {
          result[key] = _recursivelyRedact(entry.value, redactedFields);
        }
      }
      return result;
    } else if (value is List) {
      return value.map((item) => _recursivelyRedact(item, redactedFields)).toList();
    }
    return value;
  }
}
