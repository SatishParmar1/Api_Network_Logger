import 'dart:async';
import 'dart:convert';
import 'package:api_network_logger/api_network_logger.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'mocks/mock_storage.dart';

void main() {
  late MockLogStorage storage;

  Future<void> initLogger({int maxBodySize = 1000}) async {
    storage = MockLogStorage();
    await ApiLogger.instance.init(config: ApiLoggerConfig(customStorage: storage, maxBodySize: maxBodySize));
  }

  tearDown(() => ApiLogger.instance.dispose());

  http.Request newRequest() => http.Request('GET', Uri.parse('https://a.com/data'));

  test('a live stream reaches the caller while it is still open', () async {
    await initLogger();
    final server = StreamController<List<int>>();
    final client = HttpApiLoggerClient(_FakeClient((_) => http.StreamedResponse(server.stream, 200)));

    final response = await client.send(newRequest()).timeout(const Duration(seconds: 1));
    final events = StreamIterator(response.stream.transform(utf8.decoder));

    server.add(utf8.encode('data: 1\n'));
    expect(await events.moveNext().timeout(const Duration(seconds: 1)), isTrue);
    expect(events.current, 'data: 1\n');

    server.add(utf8.encode('data: 2\n'));
    expect(await events.moveNext().timeout(const Duration(seconds: 1)), isTrue);
    expect(events.current, 'data: 2\n');
    expect(storage.apiLogs, isEmpty);

    // Closing the screen cancels the stream, which completes the log
    await events.cancel();
    expect(storage.apiLogs.single.responseBody, 'data: 1\ndata: 2\n');
    expect(server.hasListener, isFalse);
  });

  test('a response nobody reads is still logged, and updated in place later', () async {
    await initLogger();
    final server = StreamController<List<int>>();
    final client = HttpApiLoggerClient(_FakeClient((_) => http.StreamedResponse(server.stream, 503)));

    final response = await client.send(newRequest());
    await Future<void>.delayed(const Duration(milliseconds: 3200));
    expect(storage.apiLogs.single.statusCode, 503);
    expect(storage.apiLogs.single.responseBody, contains('still open'));

    server.add(utf8.encode('down'));
    unawaited(server.close());
    expect(await response.stream.bytesToString(), 'down');
    expect(storage.apiLogs.single.responseBody, 'down');
  });

  test('large downloads arrive complete, and the log shows the real size', () async {
    await initLogger(maxBodySize: 100);
    final chunks = List.generate(50, (i) => utf8.encode('é' * 100)); // 10,000 bytes in total
    final client = HttpApiLoggerClient(_FakeClient((_) => http.StreamedResponse(Stream.fromIterable(chunks), 200)));

    final response = await client.get(Uri.parse('https://a.com/file'));
    expect(response.bodyBytes.length, 10000);
    expect(storage.apiLogs.single.responseBody, '${'é' * 50}\n\n[truncated: 9900 bytes omitted]');
  });

  test('a cut inside a multi-byte character is handled', () async {
    await initLogger(maxBodySize: 101);
    final client = HttpApiLoggerClient(_FakeClient((_) => http.StreamedResponse(Stream.value(utf8.encode('é' * 100)), 200)));

    await client.get(Uri.parse('https://a.com/file'));
    expect(storage.apiLogs.single.responseBody, '${'é' * 50}\n\n[truncated: 100 bytes omitted]');
  });

  test('binary responses are summarised with their real size', () async {
    await initLogger(maxBodySize: 100);
    final image = List<int>.generate(4096, (i) => 255 - i % 100);
    final client = HttpApiLoggerClient(_FakeClient((_) {
      return http.StreamedResponse(Stream.value(image), 200, headers: const {'content-type': 'image/png'});
    }));

    final response = await client.get(Uri.parse('https://a.com/i.png'));
    expect(response.bodyBytes, image);
    expect(storage.apiLogs.single.responseBody, '[Binary Content: image/png - 4.0 KB]');
  });

  test('a connection lost halfway is logged once with its error', () async {
    await initLogger();
    final client = HttpApiLoggerClient(_FakeClient((_) {
      return http.StreamedResponse(() async* {
        yield utf8.encode('part');
        throw http.ClientException('Connection closed while receiving data');
      }(), 200);
    }));

    await expectLater(client.get(Uri.parse('https://a.com/x')), throwsA(isA<http.ClientException>()));
    final log = storage.apiLogs.single;
    expect(log.statusCode, 200);
    expect(log.responseBody, 'part');
    expect(log.error, contains('Connection closed'));
    expect(log.isOffline, isFalse);
  });

  test('secrets in form posts and URLs are not stored', () async {
    await initLogger();
    final client = HttpApiLoggerClient(_FakeClient((r) => throw http.ClientException('Broken pipe', r.url)));

    await expectLater(
      client.post(Uri.parse('https://a.com/login?api_key=LEAK'), body: {'user': 'satish', 'password': 'LEAK'}),
      throwsA(isA<http.ClientException>()),
    );
    final log = storage.apiLogs.single;
    expect(jsonEncode(log.toJson()), isNot(contains('LEAK')));
    expect(log.requestBody, 'user=satish&password=[REDACTED]');
  });
}

class _FakeClient extends http.BaseClient {
  final http.StreamedResponse Function(http.BaseRequest) _respond;
  _FakeClient(this._respond);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    request.finalize();
    return _respond(request);
  }
}
