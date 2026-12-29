import 'dart:convert';
import 'package:api_network_logger/api_network_logger.dart';
import 'package:flutter_test/flutter_test.dart';
import 'mocks/mock_storage.dart';

enum _Plan { premium }

class _LoginArgs {
  @override
  String toString() => 'LoginArgs(user: _User(name: satish, password: s3cret-pass), remember: true)';
}

void main() {
  const config = ApiLoggerConfig();

  ApiLogEntry redactEntry({
    String url = 'https://test.com',
    Map<String, String> requestHeaders = const {},
    String? requestBody,
    String? responseBody,
    String? error,
    ApiLoggerConfig using = config,
  }) {
    return Redactor.redact(
      ApiLogEntry.create(
        id: '1',
        method: 'POST',
        url: url,
        requestHeaders: requestHeaders,
        requestBody: requestBody,
        statusCode: 200,
        responseHeaders: const {},
        responseBody: responseBody,
        durationMs: 1,
        error: error,
        timestamp: DateTime(2026),
        maxBodySize: using.maxBodySize,
      ),
      using,
    );
  }

  group('Default field names', () {
    for (final name in ['access_token', 'refresh_token', 'id_token', 'accessToken', 'refreshToken', 'idToken', 'apiKey', 'clientSecret', 'cardNumber']) {
      test('$name is redacted', () {
        final body = redactEntry(responseBody: jsonEncode({name: 'LEAK', 'user': 'satish'})).responseBody!;
        expect(jsonDecode(body), {name: '[REDACTED]', 'user': 'satish'});
      });
    }

    test('names only match as a whole', () {
      final body = redactEntry(responseBody: '{"token_count": 12, "secretary": "Asha"}').responseBody!;
      expect(jsonDecode(body), {'token_count': 12, 'secretary': 'Asha'});
    });

    test('Proxy-Authorization and token headers are redacted', () {
      final headers = redactEntry(requestHeaders: const {
        'proxy-authorization': 'Basic LEAK',
        'X-Access-Token': 'LEAK',
        'Accept': 'application/json',
      }).requestHeaders;
      expect(headers, {'proxy-authorization': '[REDACTED]', 'X-Access-Token': '[REDACTED]', 'Accept': 'application/json'});
    });
  });

  group('Shortened bodies', () {
    test('secrets before the cut are redacted', () {
      final body = jsonEncode({
        'access_token': 'LEAK-1',
        'profile': {'name': 'satish', 'password': 'LEAK-2', 'otp': 4321},
        'secret': {'nested': ['LEAK-3', {'deep': 'LEAK-4'}]},
        'items': List.filled(200, 'x' * 20),
      });
      final stored = redactEntry(responseBody: body, using: const ApiLoggerConfig(maxBodySize: 300)).responseBody!;

      expect(stored, isNot(contains('LEAK')));
      expect(stored, isNot(contains('4321')));
      expect(stored, contains('"access_token":"[REDACTED]"'));
      expect(stored, contains('"name":"satish"'));
      expect(stored, contains('bytes omitted]'));
    });

    test('a secret cut in half is redacted', () {
      final body = '{"user":"satish","access_token":"${'LEAK' * 200}"}';
      final stored = redactEntry(responseBody: body, using: const ApiLoggerConfig(maxBodySize: 100)).responseBody!;
      expect(stored, isNot(contains('LEAK')));
      expect(stored, matches(RegExp(r'^\{"user":"satish","access_token":"\[REDACTED\]"\n\n\[truncated: \d+ bytes omitted\]$')));
    });

    test('a nested secret that never closes is redacted', () {
      final body = '{"id":1,"secret":{"a":"LEAK","b":["${'LEAK' * 100}"]}}';
      final stored = redactEntry(responseBody: body, using: const ApiLoggerConfig(maxBodySize: 60)).responseBody!;
      expect(stored, isNot(contains('LEAK')));
      expect(stored, startsWith('{"id":1,"secret":"[REDACTED]"'));
    });

    test('JSON stored inside a JSON string is redacted', () {
      final inner = jsonEncode({'password': 'LEAK', 'id': 7});
      final whole = redactEntry(responseBody: jsonEncode({'payload': inner})).responseBody!;
      final cut = redactEntry(
        responseBody: jsonEncode({'payload': inner, 'pad': 'x' * 500}),
        using: const ApiLoggerConfig(maxBodySize: 120),
      ).responseBody!;
      final cutInside = redactEntry(
        responseBody: jsonEncode({'payload': jsonEncode({'password': 'LEAK' * 100})}),
        using: const ApiLoggerConfig(maxBodySize: 120),
      ).responseBody!;
      for (final stored in [whole, cut, cutInside]) {
        expect(stored, isNot(contains('LEAK')));
        expect(stored, contains('REDACTED'));
      }
      expect(whole, contains(r'\"id\":7'));
    });
  });

  group('URLs, forms and errors', () {
    test('query parameters and fragments', () {
      final url = redactEntry(url: 'https://a.com/cb?page=2&access_token=LEAK&api-key=LEAK#id_token=LEAK&state=ok').url;
      expect(url, 'https://a.com/cb?page=2&access_token=[REDACTED]&api-key=[REDACTED]#id_token=[REDACTED]&state=ok');
      expect(Uri.parse(url).queryParameters['page'], '2');
    });

    test('user:password in front of the host, still a valid URL', () {
      final url = redactEntry(url: 'https://satish:LEAK@a.com/x').url;
      expect(url, 'https://REDACTED@a.com/x');
      expect(Uri.parse(url).host, 'a.com');
    });

    test('ordinary URLs are untouched', () {
      const url = 'https://a.com/users/me@site.com/items?sort=name&filter[status]=open&q=a%20b';
      expect(redactEntry(url: url).url, url);
    });

    test('URL-encoded form bodies', () {
      final body = redactEntry(requestBody: 'grant_type=password&username=satish&password=LE%26AK!#LEAK&user%5Bpassword%5D=LEAK').requestBody;
      expect(body, 'grant_type=password&username=satish&password=[REDACTED]&user%5Bpassword%5D=[REDACTED]');
    });

    test('links inside a JSON body', () {
      final body = redactEntry(responseBody: jsonEncode({'next': 'https://a.com/p?access_token=LEAK&page=3'})).responseBody!;
      expect(jsonDecode(body), {'next': 'https://a.com/p?access_token=[REDACTED]&page=3'});
    });

    test('error text and redirect headers', () {
      final entry = Redactor.redact(
        ApiLogEntry(
          id: '1',
          method: 'GET',
          url: 'https://a.com',
          requestHeaders: const {},
          responseHeaders: const {'location': 'https://a.com/cb?code=1&token=LEAK'},
          error: 'ClientException with SocketException: Failed host lookup, uri=https://a.com/x?token=LEAK&page=1',
          durationMs: 1,
          timestamp: DateTime(2026),
        ),
        config,
      );
      expect(entry.error, contains('uri=https://a.com/x?token=[REDACTED]&page=1'));
      expect(entry.responseHeaders!['location'], 'https://a.com/cb?code=1&token=[REDACTED]');
    });

    test('plain text and HTML stay as they are', () {
      for (final body in ['<html><body class="a">Hello: world</body></html>', 'OK', '12', '"text"', 'Total: 5, page: 2']) {
        expect(redactEntry(responseBody: body).responseBody, body);
      }
    });

    test('redacting twice changes nothing more', () {
      const body = '{"token":"LEAK","x":"a?token=LEAK"}';
      final once = redactEntry(responseBody: body);
      final twice = Redactor.redact(once, config);
      expect(twice.responseBody, once.responseBody);
      const text = 'State(password: LEAK, token=LEAK)';
      final first = Redactor.redactMap(const {'s': text}, config);
      expect(first['s'], isNot(contains('LEAK')));
      expect(Redactor.redactMap(first, config), first);
    });

    test('large broken bodies are handled quickly', () {
      final body = '{"a":[${List.filled(9000, '{"k":"v=1: x"}').join(',')}';
      final watch = Stopwatch()..start();
      redactEntry(responseBody: body, using: const ApiLoggerConfig(maxBodySize: 200000));
      expect(watch.elapsedMilliseconds, lessThan(1000));
    });
  });

  group('Navigation and system traces', () {
    late MockLogStorage storage;

    setUp(() async {
      storage = MockLogStorage();
      await ApiLogger.instance.init(config: ApiLoggerConfig(customStorage: storage));
    });
    tearDown(() => ApiLogger.instance.dispose());

    test('route arguments are redacted, and objects no longer lose the log', () async {
      await ApiLogger.instance.logNavigation(
        fromRoute: '/login?token=LEAK',
        toRoute: '/reset?token=LEAK&step=2',
        arguments: {
          'password': 'LEAK',
          'args': _LoginArgs(),
          'plan': _Plan.premium,
          'at': DateTime(2026, 1, 2),
          'ratio': double.nan,
          'nested': {1: {'x'}},
        },
      );
      final log = storage.navLogs.single;
      expect(log.fromRoute, '/login?token=[REDACTED]');
      expect(log.toRoute, '/reset?token=[REDACTED]&step=2');
      expect(log.arguments, {
        'password': '[REDACTED]',
        'args': 'LoginArgs(user: _User(name: satish, password: [REDACTED]), remember: true)',
        'plan': 'premium',
        'at': '2026-01-02T00:00:00.000',
        'ratio': 'NaN',
        'nested': {'1': ['x']},
      });
      expect(() => log.toDbMap(), returnsNormally);
    });

    test('system traces are redacted', () async {
      await ApiLogger.instance.logSystemTrace('ws_frame_in', {
        'payload': '{"event":"auth","access_token":"LEAK"}',
        'uri': 'app://open?token=LEAK&id=5',
        'refreshToken': 'LEAK',
        'count': 3,
      });
      expect(storage.systemTraces.single.data, {
        'payload': '{"event":"auth","access_token":"[REDACTED]"}',
        'uri': 'app://open?token=[REDACTED]&id=5',
        'refreshToken': '[REDACTED]',
        'count': 3,
      });
    });

    test('heatmap routes are redacted', () async {
      await ApiLogger.instance.logHeatmapEvent(
        x: 1, y: 1, screenWidth: 10, screenHeight: 10, route: '/reset?token=LEAK', timestamp: DateTime(2026),
      );
      expect(storage.heatmapEvents.single.route, '/reset?token=[REDACTED]');
    });

    test('data that contains itself is still logged', () async {
      final loop = <String, dynamic>{'id': 1};
      loop['self'] = loop;
      await ApiLogger.instance.logSystemTrace('loop', loop);
      expect(() => storage.systemTraces.single.toDbMap(), returnsNormally);
    });
  });
}
