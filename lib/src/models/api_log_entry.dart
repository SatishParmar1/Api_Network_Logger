import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';

/// Represents a captured API request and response log.
@immutable
class ApiLogEntry {
  /// The unique identifier of the log entry.
  final String id;

  /// The HTTP method used (e.g. GET, POST, PUT, DELETE).
  final String method;

  /// The full destination URL string.
  final String url;

  /// The map of HTTP request headers.
  final Map<String, String> requestHeaders;

  /// The raw or truncated request body string.
  final String? requestBody;

  /// The HTTP response status code, or null if the request failed.
  final int? statusCode;

  /// The map of HTTP response headers.
  final Map<String, String>? responseHeaders;

  /// The raw, truncated, or compressed response body string.
  final String? responseBody;

  /// The total round-trip duration in milliseconds.
  final int durationMs;

  /// The error message or exception details if the request failed.
  final String? error;

  /// The exact timestamp when this request was recorded.
  final DateTime timestamp;

  /// Whether the device was offline when the request occurred.
  final bool isOffline;

  /// Whether the request or response body is stored compressed.
  final bool isCompressed;

  /// Optional contextual information about the device (OS, version, platform, etc.).
  final Map<String, dynamic>? deviceContext;

  /// Creates a new immutable [ApiLogEntry].
  const ApiLogEntry({
    required this.id,
    required this.method,
    required this.url,
    required this.requestHeaders,
    this.requestBody,
    this.statusCode,
    this.responseHeaders,
    this.responseBody,
    required this.durationMs,
    this.error,
    required this.timestamp,
    this.isOffline = false,
    this.isCompressed = false,
    this.deviceContext,
  });

  /// Factory constructor to create a new entry with intelligent compression/truncation logic.
  ///
  /// Pass [responseSize] (in bytes) when [responseBody] is only the first part of a larger
  /// response, so the stored summary shows the real size.
  factory ApiLogEntry.create({
    required String id,
    required String method,
    required String url,
    required Map<String, String> requestHeaders,
    required String? requestBody,
    required int? statusCode,
    required Map<String, String>? responseHeaders,
    required String? responseBody,
    required int durationMs,
    required String? error,
    required DateTime timestamp,
    bool isOffline = false,
    int maxBodySize = 100 * 1024, // 100KB default
    bool enableCompression = true,
    Map<String, dynamic>? deviceContext,
    int? responseSize,
  }) {
    // Process Request Body
    final processedReqBody = _processBody(
      body: requestBody,
      headers: requestHeaders,
      maxBodySize: maxBodySize,
    );

    // Process Response Body
    final processedRespBody = _processBody(
      body: responseBody,
      headers: responseHeaders,
      maxBodySize: maxBodySize,
      fullSize: responseSize,
    );

    // Determine if we should compress based on content sizes
    // We only compress if payload is over 10KB to avoid overhead
    final totalSize = (processedReqBody?.length ?? 0) + (processedRespBody?.length ?? 0);
    final shouldCompress = enableCompression && totalSize > 10 * 1024 && !kIsWeb;

    return ApiLogEntry(
      id: id,
      method: method,
      url: url,
      requestHeaders: requestHeaders,
      requestBody: processedReqBody,
      statusCode: statusCode,
      responseHeaders: responseHeaders,
      responseBody: processedRespBody,
      durationMs: durationMs,
      error: error,
      timestamp: timestamp,
      isOffline: isOffline,
      isCompressed: shouldCompress,
      deviceContext: deviceContext,
    );
  }

  /// Process the body to handle truncation and binary file summary
  static String? _processBody({
    required String? body,
    required Map<String, String>? headers,
    required int maxBodySize,
    int? fullSize,
  }) {
    if (body == null || body.isEmpty) return body;

    // Detect binary content from headers
    final contentType = _getContentType(headers);
    if (contentType != null && _isBinaryType(contentType)) {
      return '[Binary Content: $contentType - ${_formatBytes(fullSize ?? body.length)}]';
    }

    // Already a summary of content that cannot be shown as text
    if (body.startsWith('[Binary')) return body;

    // Handle large body truncation
    if (body.length > maxBodySize) {
      final kept = body.substring(0, maxBodySize);
      final omitted = fullSize != null ? fullSize - utf8.encode(kept).length : body.length - maxBodySize;
      return '$kept\n\n[truncated: $omitted bytes omitted]';
    }

    // The caller already left out the end of the body
    final size = fullSize != null ? utf8.encode(body).length : 0;
    if (fullSize != null && fullSize > size) {
      return '$body\n\n[truncated: ${fullSize - size} bytes omitted]';
    }

    return body;
  }

  static String? _getContentType(Map<String, String>? headers) {
    if (headers == null) return null;
    for (final entry in headers.entries) {
      if (entry.key.toLowerCase() == 'content-type') {
        return entry.value;
      }
    }
    return null;
  }

  static bool _isBinaryType(String contentType) {
    final mime = contentType.toLowerCase();
    return mime.contains('image/') ||
        mime.contains('video/') ||
        mime.contains('audio/') ||
        mime.contains('application/octet-stream') ||
        mime.contains('application/zip') ||
        mime.contains('application/pdf') ||
        mime.contains('multipart/form-data');
  }

  static String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  /// Convert to raw JSON map suitable for exports (fully uncompressed plain text)
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'method': method,
      'url': url,
      'requestHeaders': requestHeaders,
      'requestBody': requestBody,
      'statusCode': statusCode,
      'responseHeaders': responseHeaders,
      'responseBody': responseBody,
      'durationMs': durationMs,
      'error': error,
      'timestamp': timestamp.toIso8601String(),
      'isOffline': isOffline,
      'deviceContext': deviceContext,
    };
  }

  /// Generates a runnable cURL command string for the API request.
  String toCurlCommand() {
    final buffer = StringBuffer('curl -X $method');
    
    // Append headers
    requestHeaders.forEach((key, value) {
      buffer.write(' -H "$key: $value"');
    });

    // Append body if present
    if (requestBody != null && requestBody!.isNotEmpty && requestBody!.length < 10000) {
      final escapedBody = requestBody!.replaceAll('"', '\\"').replaceAll('\n', ' ');
      buffer.write(' -d "$escapedBody"');
    }

    buffer.write(' "$url"');
    return buffer.toString();
  }

  /// Create instance from standard JSON map
  factory ApiLogEntry.fromJson(Map<String, dynamic> json) {
    return ApiLogEntry(
      id: json['id'] as String,
      method: json['method'] as String,
      url: json['url'] as String,
      requestHeaders: Map<String, String>.from(json['requestHeaders'] as Map),
      requestBody: json['requestBody'] as String?,
      statusCode: json['statusCode'] as int?,
      responseHeaders: json['responseHeaders'] != null
          ? Map<String, String>.from(json['responseHeaders'] as Map)
          : null,
      responseBody: json['responseBody'] as String?,
      durationMs: json['durationMs'] as int,
      error: json['error'] as String?,
      timestamp: DateTime.parse(json['timestamp'] as String),
      isOffline: json['isOffline'] as bool? ?? false,
      isCompressed: false, // Exported JSON is always uncompressed
      deviceContext: json['deviceContext'] as Map<String, dynamic>?,
    );
  }

  /// Convert to database map representation (with binary blob for compressed payload or stringified json)
  Map<String, dynamic> toDbMap() {
    // Stringify complex structures
    final reqHeadersStr = jsonEncode(requestHeaders);
    final respHeadersStr = responseHeaders != null ? jsonEncode(responseHeaders) : null;
    final deviceContextStr = deviceContext != null ? jsonEncode(deviceContext) : null;

    dynamic dbReqBody;
    dynamic dbRespBody;

    if (isCompressed) {
      dbReqBody = requestBody != null ? _compress(requestBody!) : null;
      dbRespBody = responseBody != null ? _compress(responseBody!) : null;
    } else {
      dbReqBody = requestBody;
      dbRespBody = responseBody;
    }

    return {
      'id': id,
      'method': method,
      'url': url,
      'request_headers': reqHeadersStr,
      'request_body': dbReqBody,
      'status_code': statusCode,
      'response_headers': respHeadersStr,
      'response_body': dbRespBody,
      'duration_ms': durationMs,
      'error': error,
      'timestamp': timestamp.toIso8601String(),
      'is_offline': isOffline ? 1 : 0,
      'is_compressed': isCompressed ? 1 : 0,
      'device_context': deviceContextStr,
    };
  }

  /// Rebuild instance from a database row map
  factory ApiLogEntry.fromDbMap(Map<String, dynamic> map) {
    final isCompressed = (map['is_compressed'] as int? ?? 0) == 1;

    String? decompressedReqBody;
    String? decompressedRespBody;

    if (isCompressed) {
      final reqBlob = map['request_body'];
      final respBlob = map['response_body'];
      decompressedReqBody = reqBlob != null ? _decompress(reqBlob) : null;
      decompressedRespBody = respBlob != null ? _decompress(respBlob) : null;
    } else {
      decompressedReqBody = map['request_body'] as String?;
      decompressedRespBody = map['response_body'] as String?;
    }

    return ApiLogEntry(
      id: map['id'] as String,
      method: map['method'] as String,
      url: map['url'] as String,
      requestHeaders: Map<String, String>.from(
        jsonDecode(map['request_headers'] as String) as Map,
      ),
      requestBody: decompressedReqBody,
      statusCode: map['status_code'] as int?,
      responseHeaders: map['response_headers'] != null
          ? Map<String, String>.from(jsonDecode(map['response_headers'] as String) as Map)
          : null,
      responseBody: decompressedRespBody,
      durationMs: map['duration_ms'] as int,
      error: map['error'] as String?,
      timestamp: DateTime.parse(map['timestamp'] as String),
      isOffline: (map['is_offline'] as int? ?? 0) == 1,
      isCompressed: isCompressed,
      deviceContext: map['device_context'] != null
          ? Map<String, dynamic>.from(jsonDecode(map['device_context'] as String) as Map)
          : null,
    );
  }

  // Compression helper using standard zlib via dynamic imports or fallback
  static Uint8List _compress(String text) {
    final bytes = utf8.encode(text);
    // Standard ZLib compression
    // import 'dart:io' is safe because it is run only under !kIsWeb, but to support Web compile
    // we use a utility method.
    return Uint8List.fromList(zlib.encode(bytes));
  }

  static String _decompress(dynamic blob) {
    if (blob is String) return blob; // Fallback if it didn't write as BLOB
    final bytes = Uint8List.fromList(List<int>.from(blob));
    return utf8.decode(zlib.decode(bytes));
  }
}
