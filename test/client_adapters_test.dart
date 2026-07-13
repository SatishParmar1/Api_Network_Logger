import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:api_network_logger/api_network_logger.dart';
import 'package:dio/dio.dart' as dio;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'mocks/mock_storage.dart';

void main() {
  group('Client Adapters & Concurrency Interception Tests', () {
    late MockLogStorage mockStorage;

    setUp(() async {
      mockStorage = MockLogStorage();
      await ApiLogger.instance.init(
        config: ApiLoggerConfig(customStorage: mockStorage),
      );
    });

    tearDown(() async {
      await ApiLogger.instance.dispose();
    });

    test('HTTP API Client wrapper intercepts, logs, and clones streamed response bytes', () async {
      final mockInnerClient = _MockHttpClient((request) async {
        return http.Response(
          '{"reply": "ok"}',
          201,
          headers: {'content-type': 'application/json'},
          request: request,
        );
      });

      final loggingClient = HttpApiLoggerClient(mockInnerClient);

      // Fire actual GET request
      final response = await loggingClient.get(Uri.parse('https://mockapi.org/items/45'));

      // 1. Verify standard response behavior is unchanged for the caller
      expect(response.statusCode, 201);
      expect(response.body, '{"reply": "ok"}');

      // 2. Verify that log was recorded in mock storage
      final logs = await mockStorage.getApiLogs();
      expect(logs.length, 1);
      expect(logs.first.url, 'https://mockapi.org/items/45');
      expect(logs.first.method, 'GET');
      expect(logs.first.statusCode, 201);
      expect(logs.first.responseBody, '{"reply":"ok"}');
    });

    test('Dio Interceptor correctly logs success response paths and maps timing key', () async {
      final dioInstance = dio.Dio();
      dioInstance.interceptors.add(DioApiLoggerInterceptor());

      // We will mock Dio's HTTP adapter to skip actual network calls and return a test response
      final mockAdapter = _MockDioAdapter();
      dioInstance.httpClientAdapter = mockAdapter;

      mockAdapter.responsePayload = '{"status": "saved"}';
      mockAdapter.statusCode = 200;

      // Make GET call
      final response = await dioInstance.get('https://mydomain.com/users');

      expect(response.statusCode, 200);
      expect(response.data, isA<Map>());
      expect(response.data['status'], 'saved');

      // Check logged entries
      final logs = await mockStorage.getApiLogs();
      expect(logs.length, 1);
      expect(logs.first.url, 'https://mydomain.com/users');
      expect(logs.first.statusCode, 200);
      expect(logs.first.responseBody, contains('"status":"saved"'));
    });

    test('Concurrency Safe: Parallel simultaneous requests are timed and stored with correct pairing', () async {
      final mockInnerClient = _MockHttpClient((request) async {
        // Intentionally delay responses to simulate network latency differences
        final index = int.parse(request.url.pathSegments.last);
        await Future.delayed(Duration(milliseconds: 200 - (index * 40)));
        return http.Response(
          '{"id": $index}',
          200,
          request: request,
        );
      });

      final client = HttpApiLoggerClient(mockInnerClient);

      // Fire 4 parallel requests simultaneously
      await Future.wait([
        client.get(Uri.parse('https://latency.org/test/0')),
        client.get(Uri.parse('https://latency.org/test/1')),
        client.get(Uri.parse('https://latency.org/test/2')),
        client.get(Uri.parse('https://latency.org/test/3')),
      ]);

      final logs = await mockStorage.getApiLogs();
      expect(logs.length, 4);

      // Assert each log is correctly paired with its respective index and body payload
      for (final log in logs) {
        final segments = Uri.parse(log.url).pathSegments;
        final indexStr = segments.last;
        expect(log.responseBody, contains('"id":$indexStr'));
      }
    });
  });
}

/// Simple Mock client for standard `http` package
class _MockHttpClient extends http.BaseClient {
  final Future<http.Response> Function(http.BaseRequest) _handler;
  _MockHttpClient(this._handler);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final response = await _handler(request);
    return http.StreamedResponse(
      Stream.value(response.bodyBytes),
      response.statusCode,
      headers: response.headers,
      request: request,
    );
  }
}

/// Simple Mock HttpClientAdapter for `dio` package
class _MockDioAdapter implements dio.HttpClientAdapter {
  String responsePayload = '';
  int statusCode = 200;

  @override
  Future<dio.ResponseBody> fetch(
    dio.RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final data = utf8.encode(responsePayload);
    return dio.ResponseBody(
      Stream.value(Uint8List.fromList(data)),
      statusCode,
      headers: {
        'content-type': ['application/json']
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
