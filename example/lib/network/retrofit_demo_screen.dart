import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import 'package:api_network_logger/api_network_logger.dart';
import '../../shared/demo_scaffold.dart';

class RetrofitDemoScreen extends StatefulWidget {
  const RetrofitDemoScreen({super.key});

  @override
  State<RetrofitDemoScreen> createState() => _RetrofitDemoScreenState();
}

class _RetrofitDemoScreenState extends State<RetrofitDemoScreen> {
  final _dio = Dio()..interceptors.add(DioApiLoggerInterceptor());
  String _onScreenResult = 'Attach DioApiLoggerInterceptor to the same Dio instance passed into the Retrofit client.';

  Future<void> _triggerRetrofitCall() async {
    setState(() => _onScreenResult = 'Firing Retrofit-backed request...');
    try {
      final res = await _dio.get('https://jsonplaceholder.typicode.com/posts/1');
      if (!mounted) return;
      setState(() => _onScreenResult = 'Retrofit Call SUCCESS (logged via inherited interceptor):\n${res.data}');
      showDemoSnackbar(context, 'retrofit_success');
    } catch (e) {
      if (!mounted) return;
      setState(() => _onScreenResult = 'Retrofit Call FAILED:\n$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return DemoScaffold(
      title: 'Retrofit Integration',
      sourceTag: 'api_log',
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ElevatedButton.icon(
              icon: const Icon(Icons.flash_on_rounded),
              label: const Text('Simulate Retrofit Client Request', style: TextStyle(fontWeight: FontWeight.bold)),
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2CAC5C), foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 14)),
              onPressed: _triggerRetrofitCall,
            ),
            const SizedBox(height: 24),

            const Text(
              'RETROFIT INTEGRATION EXAMPLE CODE',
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
                '// Retrofit inherits our custom interceptors automatically!\n'
                'final dio = Dio(BaseOptions(baseUrl: "https://api.mycorp.com"));\n'
                'dio.interceptors.add(DioApiLoggerInterceptor());\n'
                'final apiClient = RestClient(dio); // generated Retrofit Client',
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
