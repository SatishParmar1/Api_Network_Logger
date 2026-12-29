import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:api_network_logger/api_network_logger.dart';
import '../../shared/demo_scaffold.dart';

class RedactionDemoScreen extends StatefulWidget {
  const RedactionDemoScreen({super.key});

  @override
  State<RedactionDemoScreen> createState() => _RedactionDemoScreenState();
}

class _RedactionDemoScreenState extends State<RedactionDemoScreen> {
  final _authController = TextEditingController(text: 'Bearer secret_auth_token_9982');
  final _passwordController = TextEditingController(text: 'satish_parmar_secret_password');
  String _actualDbResult = 'Send a test request to inspect database redaction.';

  Future<void> _sendTestRequest() async {
    setState(() => _actualDbResult = 'Logging request...');

    // Log the API call containing sensitive parameters
    final requestHeaders = {
      'Content-Type': 'application/json',
      'Authorization': _authController.text,
      'Cookie': 'session=secret_session_id',
    };
    final requestBody = jsonEncode({
      'user': 'developer_satish',
      'password': _passwordController.text,
      'nested': {
        'cvv': 456,
        'secret': 'tractal_secret_token_123',
      }
    });

    // Directly trigger log API (which runs Redactor natively before storage writing!)
    await ApiLogger.instance.logApi(ApiLogEntry(
      id: ApiLogger.newLogId(),
      method: 'POST',
      url: 'https://jsonplaceholder.typicode.com/posts',
      requestHeaders: requestHeaders,
      requestBody: requestBody,
      statusCode: 200,
      responseBody: '{"status": "authorized"}',
      durationMs: 140,
      timestamp: DateTime.now(),
    ));

    // Instantly query back the latest logged entry from SQLite storage!
    final entries = await ApiLogger.instance.getApiLogs(limit: 1);
    if (entries.isNotEmpty) {
      final entry = entries.first;
      final actualStoredData = {
        'url': entry.url,
        'headers_stored': entry.requestHeaders,
        'body_stored': jsonDecode(entry.requestBody ?? '{}'),
      };
      if (!mounted) return;
      setState(() {
        _actualDbResult = const JsonEncoder.withIndent('  ').convert(actualStoredData);
      });
      showDemoSnackbar(context, 'pii_redacted_and_stored');
    } else {
      if (!mounted) return;
      setState(() => _actualDbResult = 'Logged but failed to query back immediately.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return DemoScaffold(
      title: 'PII Redactor Demo',
      sourceTag: 'api_log',
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Sensitive fields input
            Card(
              elevation: 0,
              color: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: Colors.black12)),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    const Text('SENSITIVE CREDENTIAL FIELDS', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.black45, letterSpacing: 1.1)),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _authController,
                      decoration: const InputDecoration(labelText: 'Authorization Header', border: OutlineInputBorder(), prefixIcon: Icon(Icons.lock_rounded)),
                      style: const TextStyle(fontSize: 12),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _passwordController,
                      obscureText: true,
                      decoration: const InputDecoration(labelText: 'Password Field', border: OutlineInputBorder(), prefixIcon: Icon(Icons.key_rounded)),
                      style: const TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),

            ElevatedButton.icon(
              icon: const Icon(Icons.security_rounded),
              label: const Text('Send Test Request & Verify SQLite Content', style: TextStyle(fontWeight: FontWeight.bold)),
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2CAC5C), foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 14)),
              onPressed: _sendTestRequest,
            ),
            const SizedBox(height: 24),

            const Text(
              'ACTUAL STORED SQLITE ENTRY (VISUALLY VERIFIED REDACTION)',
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
                _actualDbResult,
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
