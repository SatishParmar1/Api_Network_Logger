import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import 'package:api_network_logger/api_network_logger.dart';
import '../../shared/demo_scaffold.dart';

class DioDemoScreen extends StatefulWidget {
  const DioDemoScreen({super.key});

  @override
  State<DioDemoScreen> createState() => _DioDemoScreenState();
}

class _DioDemoScreenState extends State<DioDemoScreen> {
  final _dio = Dio()..interceptors.add(DioApiLoggerInterceptor());
  String _onScreenResult = 'No request triggered yet.';

  Future<void> _triggerGet() async {
    setState(() => _onScreenResult = 'Sending GET...');
    try {
      final res = await _dio.get('https://jsonplaceholder.typicode.com/posts/1');
      if (!mounted) return;
      setState(() => _onScreenResult = 'GET SUCCESS:\n${res.data}');
      showDemoSnackbar(context, 'dio_get_success');
    } catch (e) {
      if (!mounted) return;
      setState(() => _onScreenResult = 'GET ERROR:\n$e');
      showDemoSnackbar(context, 'dio_get_error');
    }
  }

  Future<void> _triggerPost() async {
    setState(() => _onScreenResult = 'Sending POST...');
    try {
      final res = await _dio.post(
        'https://jsonplaceholder.typicode.com/posts',
        data: {'title': 'Tractal Solutions', 'body': 'Custom API Logger', 'userId': 1},
      );
      if (!mounted) return;
      setState(() => _onScreenResult = 'POST SUCCESS:\n${res.data}');
      showDemoSnackbar(context, 'dio_post_success');
    } catch (e) {
      if (!mounted) return;
      setState(() => _onScreenResult = 'POST ERROR:\n$e');
      showDemoSnackbar(context, 'dio_post_error');
    }
  }

  Future<void> _trigger404() async {
    setState(() => _onScreenResult = 'Sending GET (404)...');
    try {
      await _dio.get('https://jsonplaceholder.typicode.com/posts/0');
      if (!mounted) return;
      setState(() => _onScreenResult = '404 SUCCESS (Unexpected)');
    } catch (e) {
      if (!mounted) return;
      setState(() => _onScreenResult = '404 ERROR (Logged correctly):\n$e');
      showDemoSnackbar(context, 'dio_404_error');
    }
  }

  Future<void> _triggerTimeout() async {
    setState(() => _onScreenResult = 'Sending GET with 1ms timeout...');
    try {
      await _dio.get(
        'https://jsonplaceholder.typicode.com/posts/1',
        options: Options(
          receiveTimeout: const Duration(milliseconds: 1),
          sendTimeout: const Duration(milliseconds: 1),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _onScreenResult = 'TIMEOUT ERROR (Logged correctly):\n$e');
      showDemoSnackbar(context, 'dio_timeout_error');
    }
  }

  @override
  Widget build(BuildContext context) {
    return DemoScaffold(
      title: 'Dio REST Client',
      sourceTag: 'api_log',
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Control buttons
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
            Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.orange, foregroundColor: Colors.white),
                    onPressed: _trigger404,
                    child: const Text('Trigger 404'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent, foregroundColor: Colors.white),
                    onPressed: _triggerTimeout,
                    child: const Text('Trigger Timeout'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),

            // Live result terminal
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
