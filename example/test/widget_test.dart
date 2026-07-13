import 'package:flutter_test/flutter_test.dart';
import 'package:api_network_logger_example/main.dart';

void main() {
  testWidgets('Dashboard boots up smoke test', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(const MyApp());

    // Verify that our dashboard title is present on the screen.
    expect(find.text('Tractal DevConsole'), findsOneWidget);
  });
}
