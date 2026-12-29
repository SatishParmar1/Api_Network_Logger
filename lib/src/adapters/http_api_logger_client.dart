import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import '../api_logger_base.dart';
import '../models/api_log_entry.dart';
import '../security/redactor.dart';
import '../utils/log_id.dart';
import '../utils/offline_detector.dart';

/// An HTTP Client wrapper for the `http` package that intercepts, times, and logs API calls.
///
/// The response is passed on as it arrives, so downloads and live streams such as
/// server-sent events keep working. Only the first `maxBodySize` bytes are kept for the log.
class HttpApiLoggerClient extends http.BaseClient {
  final http.Client _inner;

  /// A response still open after this time is logged without its body, then
  /// updated when it ends. Live streams may never end, and callers may never read them.
  static const Duration _openResponseLogDelay = Duration(seconds: 3);

  /// Creates a client wrapping a standard [http.Client].
  /// If [inner] is omitted, defaults to creating a fresh [http.Client].
  HttpApiLoggerClient([http.Client? inner]) : _inner = inner ?? http.Client();

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (!ApiLogger.instance.isInitialized) {
      return _inner.send(request);
    }
    final call = _LoggedCall(request);

    final http.StreamedResponse response;
    try {
      response = await _inner.send(request);
    } catch (e, stack) {
      call.log(error: e);
      developer.log('API Logger Client: Captured exception.', error: e, stackTrace: stack);
      rethrow;
    }

    return http.StreamedResponse(
      _captureBody(call, response),
      response.statusCode,
      contentLength: response.contentLength,
      request: response.request,
      headers: response.headers,
      isRedirect: response.isRedirect,
      persistentConnection: response.persistentConnection,
      reasonPhrase: response.reasonPhrase,
    );
  }

  /// Passes the response bytes through unchanged, and logs the call once they end.
  Stream<List<int>> _captureBody(_LoggedCall call, http.StreamedResponse response) {
    final captureLimit = ApiLogger.instance.config.maxBodySize;
    final captured = BytesBuilder(copy: false);
    var totalBytes = 0;
    var isLogged = false;

    final openTimer = Timer(_openResponseLogDelay, () {
      call.log(response: response, body: '[Response still open - body not complete yet]');
    });

    void finish({Object? error}) {
      if (isLogged) return;
      isLogged = true;
      openTimer.cancel();
      call.log(
        response: response,
        body: _decodeBody(captured.takeBytes(), totalBytes),
        bodySize: totalBytes,
        error: error,
      );
    }

    late final StreamController<List<int>> controller;
    StreamSubscription<List<int>>? subscription;
    controller = StreamController<List<int>>(
      sync: true,
      onListen: () {
        subscription = response.stream.listen(
          (chunk) {
            final room = captureLimit - captured.length;
            if (room > 0) captured.add(chunk.length <= room ? chunk : chunk.sublist(0, room));
            totalBytes += chunk.length;
            controller.add(chunk);
          },
          onError: (Object error, StackTrace stack) {
            finish(error: error);
            controller.addError(error, stack);
          },
          onDone: () {
            finish();
            controller.close();
          },
        );
      },
      onPause: () => subscription?.pause(),
      onResume: () => subscription?.resume(),
      onCancel: () {
        finish();
        return subscription?.cancel();
      },
    );
    return controller.stream;
  }

  static String _decodeBody(Uint8List bytes, int totalBytes) {
    // A cut can fall inside a multi-byte character, which is at most 4 bytes long
    final maxTrim = totalBytes > bytes.length ? 3 : 0;
    for (var trim = 0; trim <= maxTrim && trim <= bytes.length; trim++) {
      try {
        return utf8.decode(Uint8List.sublistView(bytes, 0, bytes.length - trim));
      } catch (_) {
        // Try again with one byte less
      }
    }
    return '[Binary/Unparseable Response Body - Length: $totalBytes B]';
  }

  @override
  void close() {
    _inner.close();
    super.close();
  }
}

/// One request on its way, with what is needed to log it when it ends.
class _LoggedCall {
  final http.BaseRequest _request;
  final String _id = generateLogId();
  final Stopwatch _stopwatch = Stopwatch()..start();
  final String? _requestBody;

  _LoggedCall(this._request) : _requestBody = _describeRequestBody(_request);

  static String? _describeRequestBody(http.BaseRequest request) {
    try {
      if (request is http.Request) {
        return request.body;
      }
      if (request is http.MultipartRequest) {
        final config = ApiLogger.instance.config;
        final fields = request.fields
            .map((k, v) => MapEntry(k, Redactor.isSensitiveName(k, config) ? '[REDACTED]' : v))
            .toString();
        final files = request.files.map((f) => '${f.field}: ${f.filename} (${f.length} B)').join(', ');
        return '[Multipart Fields: $fields | Files: $files]';
      }
    } catch (_) {
      return '[Unparseable Request Body]';
    }
    return null;
  }

  /// Logs in the background. Logging again with a complete response replaces the first record.
  void log({http.StreamedResponse? response, String? body, int? bodySize, Object? error}) {
    try {
      final config = ApiLogger.instance.config;
      ApiLogger.instance.logApi(ApiLogEntry.create(
        id: _id,
        method: _request.method,
        url: _request.url.toString(),
        requestHeaders: _request.headers,
        requestBody: _requestBody,
        statusCode: response?.statusCode,
        responseHeaders: response?.headers,
        responseBody: body,
        responseSize: bodySize,
        durationMs: _stopwatch.elapsedMilliseconds,
        error: error?.toString(),
        timestamp: DateTime.now(),
        isOffline: error != null && isOfflineError(error),
        maxBodySize: config.maxBodySize,
        enableCompression: config.enableCompression,
      ));
    } catch (e, stack) {
      // Logging must never break the app's own request
      developer.log('API Logger Client: Failed to log a call.', error: e, stackTrace: stack);
    }
  }
}
