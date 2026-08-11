import 'package:flutter/material.dart';
import 'package:api_network_logger/api_network_logger.dart';
import '../../shared/demo_scaffold.dart';

class GoRouterDemoScreen extends StatefulWidget {
  const GoRouterDemoScreen({super.key});

  @override
  State<GoRouterDemoScreen> createState() => _GoRouterDemoScreenState();
}

class _GoRouterDemoScreenState extends State<GoRouterDemoScreen> {
  String _lastTransition = 'None recorded yet. Wire up GoRouter observers to test.';

  void _triggerGoRouterTransition() {
    ApiLogger.instance.logNavigation(
      fromRoute: '/gorouter_home',
      toRoute: '/gorouter_home/user_details/9982',
      arguments: {'user_tier': 'premium', 'client_id': 'tractal_dev_x'},
    );
    setState(() => _lastTransition = 'GoRouter Redirect transition recorded:\n/gorouter_home -> /gorouter_home/user_details/9982');
    showDemoSnackbar(context, 'gorouter_transition_logged');
  }

  @override
  Widget build(BuildContext context) {
    return DemoScaffold(
      title: 'GoRouter Transitions',
      sourceTag: 'nav_log',
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ElevatedButton.icon(
              icon: const Icon(Icons.route_rounded),
              label: const Text('Simulate GoRouter Navigation', style: TextStyle(fontWeight: FontWeight.bold)),
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2CAC5C), foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 14)),
              onPressed: _triggerGoRouterTransition,
            ),
            const SizedBox(height: 24),

            const Text(
              'GOROUTER REDIRECT AND OBSERVERS DESIGN',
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
                '// Wire observer + programmatic redirect logs:\n'
                'final router = GoRouter(\n'
                '  observers: [ApiLoggerNavigatorObserver()],\n'
                '  redirect: (context, state) {\n'
                '    ApiLogger.instance.logNavigation(\n'
                '      fromRoute: state.matchedLocation,\n'
                '      toRoute: state.uri.toString(),\n'
                '      arguments: state.extra is Map ? state.extra as Map : null,\n'
                '    );\n'
                '    return null;\n'
                '  },\n'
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
