import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../api_logger_base.dart';
import '../models/api_log_entry.dart';

/// An HTTP Client wrapper for the `http` package that intercepts, times, and logs API calls.
/// Buffers the streamed response bytes safely and re-emits a fresh stream so client streams never break.
class HttpApiLoggerClient extends http.BaseClient {
  final http.Client _inner;

  /// Creates a client wrapping a standard [http.Client].
  /// If [inner] is omitted, defaults to creating a fresh [http.Client].
  HttpApiLoggerClient([http.Client? inner]) : _inner = inner ?? http.Client();

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (!ApiLogger.instance.isInitialized) {
      return _inner.send(request);
    }
    final requestId = UniqueKey().toString();
    final startEpoch = DateTime.now().millisecondsSinceEpoch;

    // Buffer the request body for logging
    String? requestBodyStr;
    try {
      if (request is http.Request) {
        requestBodyStr = request.body;
      } else if (request is http.MultipartRequest) {
        final fields = request.fields.map((k, v) => MapEntry(k, v.toString())).toString();
        final files = request.files.map((f) => '${f.field}: ${f.filename} (${f.length} B)').join(', ');
        requestBodyStr = '[Multipart Fields: $fields | Files: $files]';
      }
    } catch (_) {
      requestBodyStr = '[Unparseable Request Body]';
    }

    try {
      final response = await _inner.send(request);
      final durationMs = DateTime.now().millisecondsSinceEpoch - startEpoch;

      // Extract response headers
      final responseHeaders = response.headers;

      // Read streamed bytes safely without consuming it irreversibly for the user
      final responseBytes = await response.stream.toBytes();
      
      String? responseBodyStr;
      try {
        responseBodyStr = utf8.decode(responseBytes);
      } catch (_) {
        responseBodyStr = '[Binary/Unparseable Response Body - Length: ${responseBytes.length} B]';
      }

      // Re-create log entry
      final entry = ApiLogEntry.create(
        id: requestId,
        method: request.method,
        url: request.url.toString(),
        requestHeaders: request.headers,
        requestBody: requestBodyStr,
        statusCode: response.statusCode,
        responseHeaders: responseHeaders,
        responseBody: responseBodyStr,
        durationMs: durationMs,
        error: null,
        timestamp: DateTime.now(),
        isOffline: false,
        maxBodySize: ApiLogger.instance.config.maxBodySize,
        enableCompression: ApiLogger.instance.config.enableCompression,
      );

      // Log in background
      ApiLogger.instance.logApi(entry);

      // Re-emit response stream cleanly so user code works seamlessly
      return http.StreamedResponse(
        Stream.value(responseBytes),
        response.statusCode,
        contentLength: response.contentLength,
        request: response.request,
        headers: response.headers,
        isRedirect: response.isRedirect,
        persistentConnection: response.persistentConnection,
        reasonPhrase: response.reasonPhrase,
      );
    } catch (e, stack) {
      final durationMs = DateTime.now().millisecondsSinceEpoch - startEpoch;

      // Check if exception indicates an offline state
      bool isOfflineEvent = false;
      if (e is SocketException ||
          e.toString().toLowerCase().contains('socketexception') ||
          e.toString().toLowerCase().contains('failed host lookup') ||
          e.toString().toLowerCase().contains('connection reset')) {
        isOfflineEvent = true;
      }

      final entry = ApiLogEntry.create(
        id: requestId,
        method: request.method,
        url: request.url.toString(),
        requestHeaders: request.headers,
        requestBody: requestBodyStr,
        statusCode: null,
        responseHeaders: null,
        responseBody: null,
        durationMs: durationMs,
        error: e.toString(),
        timestamp: DateTime.now(),
        isOffline: isOfflineEvent,
        maxBodySize: ApiLogger.instance.config.maxBodySize,
        enableCompression: ApiLogger.instance.config.enableCompression,
      );

      ApiLogger.instance.logApi(entry);

      developer.log(
        'API Logger Client: Captured exception.',
        error: e,
        stackTrace: stack,
      );
      
      rethrow;
    }
  }

  @override
  void close() {
    _inner.close();
    super.close();
  }
}
