import 'package:flutter/material.dart';
import 'package:api_network_logger/api_network_logger.dart';
import '../../shared/demo_scaffold.dart';

class GraphqlDemoScreen extends StatefulWidget {
  const GraphqlDemoScreen({super.key});

  @override
  State<GraphqlDemoScreen> createState() => _GraphqlDemoScreenState();
}

class _GraphqlDemoScreenState extends State<GraphqlDemoScreen> {
  final _client = HttpApiLoggerClient();
  String _onScreenResult = 'Triggers a real GraphQL query against Trevor Blades\' Countries API endpoint.';

  Future<void> _triggerQuery() async {
    setState(() => _onScreenResult = 'Sending GraphQL query...');
    try {
      final res = await _client.post(
        Uri.parse('https://countries.trevorblades.com/'),
        headers: {'Content-Type': 'application/json'},
        body: '{"query": "query { countries { code name emoji } }" }',
      );
      if (!mounted) return;
      setState(() => _onScreenResult = 'GraphQL SUCCESS:\n${res.body}');
      showDemoSnackbar(context, 'graphql_success');
    } catch (e) {
      if (!mounted) return;
      setState(() => _onScreenResult = 'GraphQL ERROR:\n$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return DemoScaffold(
      title: 'GraphQL API Client',
      sourceTag: 'api_log',
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ElevatedButton.icon(
              icon: const Icon(Icons.code_rounded, color: Colors.pinkAccent),
              label: const Text('Execute Trevor Blades Countries query', style: TextStyle(fontWeight: FontWeight.bold)),
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0F172A), foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 14)),
              onPressed: _triggerQuery,
            ),
            const SizedBox(height: 24),

            const Text(
              'GRAPHQL LINK OBSERVER DESIGN CODE',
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
                '// GraphQL captures operate using custom link hooks:\n'
                'class ApiLoggerGraphQLHandler extends Link {\n'
                '  // intercept queries and serialize variables dynamically\n'
                '}',
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 11,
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
                _onScreenResult,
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
