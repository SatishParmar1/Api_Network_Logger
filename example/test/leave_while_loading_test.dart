import 'dart:async';
import 'dart:io';
import 'package:api_network_logger/api_network_logger.dart';
import 'package:api_network_logger_example/app.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// A connection that fails after a while, like a phone with a bad signal.
class _SlowHttpClient implements HttpClient {
  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) {
    return Future.delayed(const Duration(seconds: 4), () => throw const SocketException('Failed host lookup'));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _SlowHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) => _SlowHttpClient();
}

void main() {
  const screens = {
    '/dio_demo': 'GET Request',
    '/http_demo': 'Trigger 404 Error',
    '/retrofit_demo': 'Simulate Retrofit Client Request',
    '/graphql_demo': 'Execute Trevor Blades Countries query',
  };

  for (final screen in screens.entries) {
    testWidgets('leaving ${screen.key} during a request causes no error', (tester) async {
      final original = HttpOverrides.current;
      HttpOverrides.global = _SlowHttpOverrides();
      addTearDown(() => HttpOverrides.global = original);
      await ApiLogger.instance.init(config: ApiLoggerConfig(customStorage: InMemoryLogStorage()));

      await tester.pumpWidget(const ExampleApp());
      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      unawaited(navigator.pushNamed(screen.key));
      await tester.pumpAndSettle();

      await tester.tap(find.text(screen.value));
      await tester.pump();
      navigator.pop();
      await tester.pumpAndSettle(); // The screen is closed now, and the request is still open
      expect(find.text(screen.value), findsNothing);
      await tester.pump(const Duration(seconds: 5));

      expect(tester.takeException(), isNull);
      await ApiLogger.instance.dispose();
    });
  }
}
