import 'package:flutter/material.dart';
import 'package:api_network_logger/api_network_logger.dart';
import '../../shared/demo_scaffold.dart';

class AutoRouteDemoScreen extends StatefulWidget {
  const AutoRouteDemoScreen({super.key});

  @override
  State<AutoRouteDemoScreen> createState() => _AutoRouteDemoScreenState();
}

class _AutoRouteDemoScreenState extends State<AutoRouteDemoScreen> {
  String _lastTransition = 'None recorded yet. Wire up AutoRoute observers to test.';

  void _triggerAutoRouteTransition() {
    ApiLogger.instance.logNavigation(
      fromRoute: '/dashboard/posts',
      toRoute: '/dashboard/posts/details_screen',
      arguments: {'post_id': 148, 'comments_expanded': true},
    );
    setState(() => _lastTransition = 'AutoRoute observer simulated transition recorded:\n/dashboard/posts -> /dashboard/posts/details_screen');
    showDemoSnackbar(context, 'autoroute_transition_logged');
  }

  @override
  Widget build(BuildContext context) {
    return DemoScaffold(
      title: 'AutoRoute Transitions',
      sourceTag: 'nav_log',
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ElevatedButton.icon(
              icon: const Icon(Icons.alt_route_rounded),
              label: const Text('Simulate AutoRoute Navigation', style: TextStyle(fontWeight: FontWeight.bold)),
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2CAC5C), foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 14)),
              onPressed: _triggerAutoRouteTransition,
            ),
            const SizedBox(height: 24),

            const Text(
              'AUTOROUTE CUSTOM OBSERVER IMPLEMENTATION CODE',
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.black54, letterSpacing: 1.1),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.grey.shade900,
                borderRadius: BorderRadius.circular(16),
              ),
              child: const SelectableText(
                '// AutoRoute integrates via standard observers inside custom app router:\n'
                'final appRouter = AppRouter();\n'
                'MaterialApp.router(\n'
                '  routerConfig: appRouter.config(\n'
                '    navigatorObservers: () => [ApiLoggerNavigatorObserver()],\n'
                '  ),\n'
                ');',
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 10.5,
                  color: Colors.greenAccent,
                ),
              ),
            ),
            const SizedBox(height: 24),

            const Text(
              'LIVE ON-SCREEN RESULT MIRROR',
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.black54, letterSpacing: 1.1),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF0F172A),
                borderRadius: BorderRadius.circular(16),
              ),
              child: SelectableText(
                _lastTransition,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 11,
                  color: Color(0xFF38BDF8),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
