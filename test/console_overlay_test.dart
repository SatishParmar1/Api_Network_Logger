import 'dart:async';
import 'package:api_network_logger/api_network_logger.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'mocks/mock_storage.dart';

/// Storage whose API log query can be held back, like a slow database.
class _SlowStorage extends MockLogStorage {
  Completer<void>? gate;

  @override
  Future<List<ApiLogEntry>> getApiLogs({
    DateTime? from,
    DateTime? to,
    int? limit,
    int? offset,
    String? method,
    List<int>? statusCodes,
    String? searchQuery,
    int? minDurationMs,
    bool? hasError,
  }) async {
    await gate?.future;
    return super.getApiLogs(
      from: from,
      to: to,
      limit: limit,
      offset: offset,
      method: method,
      statusCodes: statusCodes,
      searchQuery: searchQuery,
      minDurationMs: minDurationMs,
      hasError: hasError,
    );
  }
}

void main() {
  late _SlowStorage storage;
  final bubble = find.byIcon(Icons.bug_report_rounded);

  setUp(() async {
    storage = _SlowStorage();
    await ApiLogger.instance.init(config: ApiLoggerConfig(customStorage: storage, showOverlay: true));
  });
  tearDown(() => ApiLogger.instance.dispose());

  void addLogs(int count, {int Function(int)? status}) {
    for (var i = 0; i < count; i++) {
      storage.apiLogs.add(ApiLogEntry(
        id: 'id-$i',
        method: 'GET',
        url: 'https://a.com/item-$i',
        requestHeaders: const {},
        statusCode: status?.call(i) ?? 200,
        durationMs: 5,
        timestamp: DateTime(2026).add(Duration(minutes: i)),
      ));
    }
  }

  // No navigatorKey here on purpose: the console has to open without it
  Widget app({GlobalKey<NavigatorState>? navigatorKey, bool? enableOverlay}) {
    return MaterialApp(
      navigatorKey: navigatorKey,
      navigatorObservers: [ApiLoggerNavigatorObserver()],
      builder: (context, child) => ApiLoggerOverlay(
        enableOverlay: enableOverlay,
        child: HeatmapListener(child: child!),
      ),
      home: const Scaffold(body: Center(child: Text('Home'))),
    );
  }

  Future<void> openConsole(WidgetTester tester) async {
    await tester.tap(bubble);
    await tester.pumpAndSettle();
    expect(find.text('Developer Console'), findsOneWidget);
  }

  testWidgets('opens without a navigatorKey', (tester) async {
    addLogs(1);
    await tester.pumpWidget(app());
    await openConsole(tester);
    expect(find.text('a.com/item-0'), findsOneWidget);
  });

  testWidgets("opens when the app uses its own navigatorKey", (tester) async {
    await tester.pumpWidget(app(navigatorKey: GlobalKey<NavigatorState>()));
    await openConsole(tester);
  });

  testWidgets("opens with the logger's navigatorKey", (tester) async {
    await tester.pumpWidget(app(navigatorKey: ApiLogger.instance.navigatorKey));
    await openConsole(tester);
  });

  testWidgets('enableOverlay: false hides the button', (tester) async {
    await tester.pumpWidget(app(enableOverlay: false));
    expect(bubble, findsNothing);
    expect(find.text('Home'), findsOneWidget);
  });

  testWidgets('closing while logs are still loading causes no error', (tester) async {
    addLogs(3);
    storage.gate = Completer<void>();
    await tester.pumpWidget(app());
    await tester.tap(bubble);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();
    expect(find.text('Developer Console'), findsNothing);

    storage.gate!.complete();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('scrolling loads older logs page by page', (tester) async {
    addLogs(75);
    await tester.pumpWidget(app());
    await openConsole(tester);
    expect(find.text('a.com/item-74'), findsOneWidget);

    final list = find.descendant(of: find.byType(TabBarView), matching: find.byType(Scrollable)).last;
    await tester.scrollUntilVisible(find.text('a.com/item-0'), 400, scrollable: list, maxScrolls: 100);
    expect(find.text('a.com/item-0'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('status filters include less common codes', (tester) async {
    const codes = [200, 304, 422, 429, 503];
    addLogs(codes.length, status: (i) => codes[i]);
    await tester.pumpWidget(app());
    await openConsole(tester);

    await tester.ensureVisible(find.text('4xx'));
    await tester.tap(find.text('4xx'));
    await tester.pumpAndSettle();
    expect(find.text('422'), findsOneWidget);
    expect(find.text('429'), findsOneWidget);
    expect(find.text('200'), findsNothing);

    await tester.tap(find.text('3xx'));
    await tester.pumpAndSettle();
    expect(find.text('304'), findsOneWidget);
    expect(find.text('422'), findsNothing);
  });

  testWidgets('the console adds nothing to navigation logs or the heatmap', (tester) async {
    await tester.pumpWidget(app());
    final navLogs = storage.navLogs.length;
    await tester.tap(find.text('Home'), warnIfMissed: false);
    expect(storage.heatmapEvents.length, 1);

    await openConsole(tester);
    await tester.tap(find.text('Navigation'));
    await tester.pumpAndSettle();
    expect(storage.navLogs.length, navLogs);
    expect(storage.heatmapEvents.length, 1);
  });

  testWidgets('long route names fit on a small phone', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const longRoute = '/dashboard/customers/details/orders/history/9982/transactions/list_screen';
    storage.navLogs.add(NavigationLog(
      id: 'n',
      fromRoute: longRoute,
      toRoute: longRoute,
      arguments: const {'id': 1},
      timestamp: DateTime(2026),
    ));
    await tester.pumpWidget(app());
    await openConsole(tester);
    await tester.tap(find.text('Navigation'));
    await tester.pumpAndSettle();
    expect(find.text(longRoute), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('taps after going back belong to the screen you returned to', (tester) async {
    await tester.pumpWidget(MaterialApp(
      navigatorObservers: [ApiLoggerNavigatorObserver()],
      builder: (context, child) => HeatmapListener(child: child!),
      initialRoute: '/',
      routes: {
        '/': (_) => const Scaffold(body: Center(child: Text('Home'))),
        '/detail': (_) => const Scaffold(body: Center(child: Text('Detail'))),
      },
    ));
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    unawaited(navigator.pushNamed('/detail'));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(50, 50));
    navigator.pop();
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(50, 50));

    expect(storage.heatmapEvents.map((e) => e.route), ['/detail', '/']);
  });
}
