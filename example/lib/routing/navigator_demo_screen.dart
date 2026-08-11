import 'package:flutter/material.dart';
import 'package:api_network_logger/api_network_logger.dart';
import '../../shared/demo_scaffold.dart';

class NavigatorDemoScreen extends StatefulWidget {
  const NavigatorDemoScreen({super.key});

  @override
  State<NavigatorDemoScreen> createState() => _NavigatorDemoScreenState();
}

class _NavigatorDemoScreenState extends State<NavigatorDemoScreen> {
  String _lastTransition = 'None recorded yet in this screen session.';

  @override
  Widget build(BuildContext context) {
    return DemoScaffold(
      title: 'Navigator Transitions',
      sourceTag: 'nav_log',
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Simulation buttons
            ElevatedButton.icon(
              icon: const Icon(Icons.navigate_next_rounded),
              label: const Text('Push SubPage A', style: TextStyle(fontWeight: FontWeight.bold)),
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2CAC5C), foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 14)),
              onPressed: () {
                ApiLogger.instance.logNavigation(fromRoute: '/navigator_demo', toRoute: '/navigator_demo/page_a');
                setState(() => _lastTransition = 'Pushed: /navigator_demo -> /navigator_demo/page_a');
                showDemoSnackbar(context, 'navigator_push_page_a');
              },
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              icon: const Icon(Icons.navigate_before_rounded),
              label: const Text('Pop Back (Simulated)', style: TextStyle(fontWeight: FontWeight.bold)),
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2563EB), foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 14)),
              onPressed: () {
                ApiLogger.instance.logNavigation(fromRoute: '/navigator_demo/page_a', toRoute: '/navigator_demo');
                setState(() => _lastTransition = 'Popped: /navigator_demo/page_a -> /navigator_demo');
                showDemoSnackbar(context, 'navigator_pop_home');
              },
            ),
            const SizedBox(height: 24),

            const Text(
              'LIVE READOUT IN TRANSITION STREAM',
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
