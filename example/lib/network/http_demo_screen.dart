import 'package:flutter/material.dart';
import 'package:api_network_logger/api_network_logger.dart';
import '../../shared/demo_scaffold.dart';

class HttpDemoScreen extends StatefulWidget {
  const HttpDemoScreen({super.key});

  @override
  State<HttpDemoScreen> createState() => _HttpDemoScreenState();
}

class _HttpDemoScreenState extends State<HttpDemoScreen> {
  final _client = HttpApiLoggerClient();
  String _onScreenResult = 'No request triggered yet.';

  Future<void> _triggerGet() async {
    setState(() => _onScreenResult = 'Sending GET...');
    try {
      final res = await _client.get(Uri.parse('https://jsonplaceholder.typicode.com/posts/1'));
      if (!mounted) return;
      setState(() => _onScreenResult = 'GET SUCCESS:\n${res.body}');
      showDemoSnackbar(context, 'http_get_success');
    } catch (e) {
      if (!mounted) return;
      setState(() => _onScreenResult = 'GET ERROR:\n$e');
      showDemoSnackbar(context, 'http_get_error');
    }
  }

  Future<void> _triggerPost() async {
    setState(() => _onScreenResult = 'Sending POST...');
    try {
      final res = await _client.post(
        Uri.parse('https://jsonplaceholder.typicode.com/posts'),
        headers: {'Content-Type': 'application/json'},
        body: '{"title": "Tractal Solutions", "body": "HTTP custom logger", "userId": 1}',
      );
      if (!mounted) return;
      setState(() => _onScreenResult = 'POST SUCCESS:\n${res.body}');
      showDemoSnackbar(context, 'http_post_success');
    } catch (e) {
      if (!mounted) return;
      setState(() => _onScreenResult = 'POST ERROR:\n$e');
      showDemoSnackbar(context, 'http_post_error');
    }
  }

  Future<void> _trigger404() async {
    setState(() => _onScreenResult = 'Sending GET (404)...');
    try {
      final res = await _client.get(Uri.parse('https://jsonplaceholder.typicode.com/posts/0'));
      if (!mounted) return;
      setState(() => _onScreenResult = '404 STATUS CODE:\n${res.statusCode}');
      showDemoSnackbar(context, 'http_404_error');
    } catch (e) {
      if (!mounted) return;
      setState(() => _onScreenResult = '404 ERROR:\n$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return DemoScaffold(
      title: 'HTTP Standard Client',
      sourceTag: 'api_log',
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2563EB), foregroundColor: Colors.white),
                    onPressed: _triggerGet,
                    child: const Text('GET Request'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF10B981), foregroundColor: Colors.white),
                    onPressed: _triggerPost,
                    child: const Text('POST Request'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.orange, foregroundColor: Colors.white),
              onPressed: _trigger404,
              child: const Text('Trigger 404 Error'),
            ),
            const SizedBox(height: 24),

            const Text(
              'LIVE ON-SCREEN CONTENT MIRROR',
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
