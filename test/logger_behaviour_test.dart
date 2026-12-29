import 'dart:io';
import 'package:api_network_logger/api_network_logger.dart';
import 'package:api_network_logger/src/utils/log_id.dart';
import 'package:api_network_logger/src/utils/offline_detector.dart';
import 'package:api_network_logger/src/utils/overlay_visibility.dart';
import 'package:api_network_logger/src/utils/status_codes.dart';
import 'package:dio/dio.dart' as dio;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'mocks/mock_storage.dart';

class _TestRoute extends Route<void> {
  _TestRoute(String name, {Object? arguments}) : super(settings: RouteSettings(name: name, arguments: arguments));
}

class _UnnamedRoute extends Route<void> {}

void main() {
  group('Log IDs', () {
    test('100,000 IDs are all different', () {
      expect(List.generate(100000, (_) => generateLogId()).toSet().length, 100000);
    });

    test('are version 4 UUIDs', () {
      final uuid = RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$');
      expect(ApiLogger.newLogId(), matches(uuid));
    });
  });

  group('Overlay visibility', () {
    test('showOverlay is ignored in release builds', () {
      expect(shouldShowOverlay(forced: null, showOverlay: true, isReleaseBuild: false), isTrue);
      expect(shouldShowOverlay(forced: null, showOverlay: true, isReleaseBuild: true), isFalse);
      expect(shouldShowOverlay(forced: null, showOverlay: false, isReleaseBuild: false), isFalse);
    });

    test('enableOverlay decides when it is set', () {
      expect(shouldShowOverlay(forced: true, showOverlay: false, isReleaseBuild: true), isTrue);
      expect(shouldShowOverlay(forced: false, showOverlay: true, isReleaseBuild: false), isFalse);
    });
  });

  test('Status filters cover the whole class', () {
    expect(statusCodesInClass(4), containsAll([400, 405, 422, 429, 499]));
    expect(statusCodesInClass(4), isNot(contains(500)));
    expect(statusCodesInClass(2), containsAll([200, 206]));
    expect(statusCodesInClass(3), containsAll([301, 304]));
  });

  group('Offline detection', () {
    test('no network is offline', () {
      expect(isOfflineError(const SocketException("Failed host lookup: 'a.com'")), isTrue);
      expect(isOfflineError(const SocketException('Connection failed', osError: OSError('Network is unreachable', 101))), isTrue);
    });

    test('a slow or stopped server is not offline', () {
      expect(isOfflineError(const SocketException('Connection refused', osError: OSError('Connection refused', 111))), isFalse);
      expect(isOfflineError(const SocketException('Connection reset by peer', osError: OSError('reset', 104))), isFalse);
      expect(isOfflineError(null, message: 'The request connection took longer than 0:00:05'), isFalse);
      expect(isOfflineError(null), isFalse);
    });

    test('Dio errors are labelled correctly', () async {
      final storage = MockLogStorage();
      await ApiLogger.instance.init(config: ApiLoggerConfig(customStorage: storage));
      addTearDown(() => ApiLogger.instance.dispose());

      final options = dio.RequestOptions(path: 'https://a.com/x');
      final errors = {
        dio.DioException.connectionTimeout(timeout: const Duration(seconds: 5), requestOptions: options): false,
        dio.DioException.connectionError(
          requestOptions: options,
          reason: 'Connection refused',
          error: const SocketException('Connection refused', osError: OSError('Connection refused', 111)),
        ): false,
        dio.DioException.connectionError(
          requestOptions: options,
          reason: "Failed host lookup: 'a.com'",
          error: const SocketException("Failed host lookup: 'a.com'"),
        ): true,
      };

      for (final entry in errors.entries) {
        await storage.clearAll();
        final client = dio.Dio()
          ..interceptors.add(DioApiLoggerInterceptor())
          ..httpClientAdapter = _FailingAdapter(entry.key);
        await expectLater(client.get<void>('https://a.com/x'), throwsA(isA<dio.DioException>()));
        expect(storage.apiLogs.single.isOffline, entry.value, reason: '${entry.key.type} ${entry.key.message}');
      }
    });
  });

  group('Navigator observer', () {
    late MockLogStorage storage;
    late ApiLoggerNavigatorObserver observer;
    final home = _TestRoute('/home');
    final list = _TestRoute('/list');
    final detail = _TestRoute('/detail');

    setUp(() async {
      storage = MockLogStorage();
      await ApiLogger.instance.init(config: ApiLoggerConfig(customStorage: storage));
      observer = ApiLoggerNavigatorObserver()
        ..didPush(home, null)
        ..didPush(list, home);
    });
    tearDown(() => ApiLogger.instance.dispose());

    test('going back restores the current route and is logged', () {
      observer.didPop(list, home);
      expect(ApiLogger.instance.currentRoute, '/home');
      expect(storage.navLogs.last.fromRoute, '/list');
      expect(storage.navLogs.last.toRoute, '/home');
    });

    test('removing the visible route restores the one below', () {
      observer.didRemove(list, home);
      expect(ApiLogger.instance.currentRoute, '/home');
    });

    test('clearing the stack under a new screen keeps that screen current', () {
      observer
        ..didPush(detail, list) // pushAndRemoveUntil
        ..didRemove(list, home)
        ..didRemove(home, null);
      expect(ApiLogger.instance.currentRoute, '/detail');
      expect(storage.navLogs.length, 3);
    });

    test('replaced routes are followed when going back', () {
      observer
        ..didReplace(newRoute: detail, oldRoute: list)
        ..didPop(detail, home);
      expect(ApiLogger.instance.currentRoute, '/home');
    });

    test('closing the last route does not fail', () {
      observer
        ..didPop(list, home)
        ..didPop(home, null);
      expect(ApiLogger.instance.currentRoute, '/home');
    });

    test('the logger console is not logged as a screen', () {
      final console = _TestRoute(ApiLoggerNavigatorObserver.consoleRouteName);
      final before = storage.navLogs.length;
      observer
        ..didPush(console, list)
        ..didPop(console, list);
      expect(storage.navLogs.length, before);
      expect(ApiLogger.instance.currentRoute, '/list');
    });

    test('routes without a name are logged by type', () {
      observer.didPush(_UnnamedRoute(), list);
      expect(ApiLogger.instance.currentRoute, '_UnnamedRoute');
    });

    test('argument maps with other key types are kept', () {
      observer.didPush(_TestRoute('/x', arguments: {1: 'one'}), list);
      expect(storage.navLogs.last.arguments, {'1': 'one'});
    });
  });

  group('When SQLite cannot open', () {
    tearDown(() => ApiLogger.instance.dispose());

    test('the default storage falls back to memory and says so', () async {
      // Plugins are not available in unit tests, just like SQLite on web, Windows and Linux
      final messages = <String>[];
      final original = debugPrint;
      debugPrint = (String? message, {int? wrapWidth}) => messages.add(message ?? '');
      addTearDown(() => debugPrint = original);

      await ApiLogger.instance.init();
      expect(ApiLogger.instance.isInitialized, isTrue);
      expect(ApiLogger.instance.storage, isA<InMemoryLogStorage>());
      expect(messages.single, contains('kept in memory'));

      await ApiLogger.instance.logNavigation(toRoute: '/home');
      expect((await ApiLogger.instance.getNavigationLogs()).single.toRoute, '/home');
    });
  });
}

class _FailingAdapter implements dio.HttpClientAdapter {
  final dio.DioException error;
  _FailingAdapter(this.error);

  @override
  Future<dio.ResponseBody> fetch(dio.RequestOptions options, Stream<List<int>>? requestStream, Future<void>? cancelFuture) {
    throw error;
  }

  @override
  void close({bool force = false}) {}
}
