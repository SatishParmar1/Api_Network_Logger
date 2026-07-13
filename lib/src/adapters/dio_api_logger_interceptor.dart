import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../api_logger_base.dart';
import '../models/api_log_entry.dart';

/// Dio [Interceptor] that transparently intercepts, times, and logs API requests/responses.
/// Correctly pairs parallel concurrent requests using a generated tracking ID.
class DioApiLoggerInterceptor extends Interceptor {
  static const String _extraIdKey = 'api_logger_request_id';
  static const String _extraStartKey = 'api_logger_request_start_time';

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    if (!ApiLogger.instance.isInitialized) {
      return handler.next(options);
    }

    // Assign dynamic metadata to track timing and correlation in concurrent environments
    final requestId = UniqueKey().toString();
    options.extra[_extraIdKey] = requestId;
    options.extra[_extraStartKey] = DateTime.now().millisecondsSinceEpoch;

    return handler.next(options);
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    if (!ApiLogger.instance.isInitialized) {
      return handler.next(response);
    }

    try {
      _logDioEntry(response: response);
    } catch (e, stack) {
      debugPrint('API Logger Interceptor Error: $e\n$stack');
    }

    return handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    if (!ApiLogger.instance.isInitialized) {
      return handler.next(err);
    }

    try {
      _logDioEntry(error: err, response: err.response);
    } catch (e, stack) {
      debugPrint('API Logger Interceptor Error: $e\n$stack');
    }

    return handler.next(err);
  }

  void _logDioEntry({Response? response, DioException? error}) {
    final options = response?.requestOptions ?? error?.requestOptions;
    if (options == null) return;

    final startEpoch = options.extra[_extraStartKey] as int? ?? DateTime.now().millisecondsSinceEpoch;
    final durationMs = DateTime.now().millisecondsSinceEpoch - startEpoch;

    final url = options.uri.toString();
    final method = options.method;
    final requestHeaders = options.headers.map((key, val) => MapEntry(key, val.toString()));

    String? requestBodyStr;
    try {
      if (options.data != null) {
        if (options.data is String) {
          requestBodyStr = options.data as String;
        } else if (options.data is Map || options.data is List) {
          requestBodyStr = jsonEncode(options.data);
        } else if (options.data is FormData) {
          final formData = options.data as FormData;
          final fields = formData.fields.map((f) => '${f.key}: ${f.value}').join(', ');
          final files = formData.files.map((f) => '${f.key}: ${f.value.filename} (${f.value.length} B)').join(', ');
          requestBodyStr = '[FormData Fields: {$fields} | Files: {$files}]';
        } else {
          requestBodyStr = options.data.toString();
        }
      }
    } catch (_) {
      requestBodyStr = '[Unparseable Request Body]';
    }

    final statusCode = response?.statusCode;
    final responseHeaders = response?.headers.map.map((key, val) => MapEntry(key, val.join(', ')));

    String? responseBodyStr;
    if (response?.data != null) {
      try {
        if (response!.data is String) {
          responseBodyStr = response.data as String;
        } else if (response.data is Map || response.data is List) {
          responseBodyStr = jsonEncode(response.data);
        } else {
          responseBodyStr = response.data.toString();
        }
      } catch (_) {
        responseBodyStr = '[Unparseable Response Body]';
      }
    }

    // Detect offline exceptions specifically
    bool isOfflineEvent = false;
    String? errorMsg;

    if (error != null) {
      errorMsg = error.toString();
      final errType = error.type;
      
      if (errType == DioExceptionType.connectionError ||
          errType == DioExceptionType.connectionTimeout ||
          error.message?.toLowerCase().contains('socketexception') == true ||
          error.message?.toLowerCase().contains('failed host lookup') == true) {
        isOfflineEvent = true;
      }
    }

    final entry = ApiLogEntry.create(
      id: options.extra[_extraIdKey] as String? ?? UniqueKey().toString(),
      method: method,
      url: url,
      requestHeaders: requestHeaders,
      requestBody: requestBodyStr,
      statusCode: statusCode,
      responseHeaders: responseHeaders,
      responseBody: responseBodyStr,
      durationMs: durationMs,
      error: errorMsg,
      timestamp: DateTime.now(),
      isOffline: isOfflineEvent,
      maxBodySize: ApiLogger.instance.config.maxBodySize,
      enableCompression: ApiLogger.instance.config.enableCompression,
    );

    ApiLogger.instance.logApi(entry);
  }
}
