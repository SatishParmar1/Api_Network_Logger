import 'package:flutter_test/flutter_test.dart';
import 'package:api_network_logger_example/app.dart';

void main() {
  testWidgets('Dashboard boots up smoke test', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(const ExampleApp());

    // Verify that our dashboard title is present on the screen.
    expect(find.text('api_network_logger'), findsOneWidget);
  });
}
