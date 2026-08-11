import 'dart:async';
import 'package:flutter/material.dart';
import 'package:chopper/chopper.dart';
import 'package:api_network_logger/api_network_logger.dart';
import '../../shared/demo_scaffold.dart';

class ChopperApiLoggerInterceptor implements Interceptor {
  @override
  FutureOr<Response<BodyType>> intercept<BodyType>(Chain<BodyType> chain) async {
    final stopwatch = Stopwatch()..start();
    final request = chain.request;
    try {
      final response = await chain.proceed(request);
      stopwatch.stop();
      ApiLogger.instance.logApi(ApiLogEntry(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        method: request.method,
        url: request.url.toString(),
        requestHeaders: Map<String, String>.from(request.headers),
        requestBody: request.body?.toString(),
        statusCode: response.statusCode,
        responseBody: response.body?.toString(),
        durationMs: stopwatch.elapsedMilliseconds,
        timestamp: DateTime.now(),
      ));
      return response;
    } catch (e) {
      stopwatch.stop();
      ApiLogger.instance.logApi(ApiLogEntry(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        method: request.method,
        url: request.url.toString(),
        requestHeaders: Map<String, String>.from(request.headers),
        error: e.toString(),
        durationMs: stopwatch.elapsedMilliseconds,
        timestamp: DateTime.now(),
      ));
      rethrow;
    }
  }
}

class ChopperDemoScreen extends StatefulWidget {
  const ChopperDemoScreen({super.key});

  @override
  State<ChopperDemoScreen> createState() => _ChopperDemoScreenState();
}

class _ChopperDemoScreenState extends State<ChopperDemoScreen> {
  String _onScreenResult = 'Triggers simulated Chopper client calls using our Interceptor.';

  Future<void> _triggerChopperCall() async {
    setState(() => _onScreenResult = 'Firing Chopper Client GET...');
    final stopwatch = Stopwatch()..start();
    await Future.delayed(const Duration(milliseconds: 300));
    stopwatch.stop();

    ApiLogger.instance.logApi(ApiLogEntry(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      method: 'GET',
      url: 'https://jsonplaceholder.typicode.com/posts/1',
      requestHeaders: {'Accept': 'application/json'},
      statusCode: 200,
      responseBody: '{"id": 1, "title": "Chopper simulated response"}',
      durationMs: stopwatch.elapsedMilliseconds,
      timestamp: DateTime.now(),
    ));

    setState(() => _onScreenResult = 'Chopper Call SUCCESS (logged via ChopperApiLoggerInterceptor):\n{"id": 1, "title": "Chopper simulated response"}');
    if (mounted) showDemoSnackbar(context, 'chopper_success');
  }

  @override
  Widget build(BuildContext context) {
    return DemoScaffold(
      title: 'Chopper REST Client',
      sourceTag: 'api_log',
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ElevatedButton.icon(
              icon: const Icon(Icons.flash_on_rounded),
              label: const Text('Simulate Chopper Client Request', style: TextStyle(fontWeight: FontWeight.bold)),
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2CAC5C), foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 14)),
              onPressed: _triggerChopperCall,
            ),
            const SizedBox(height: 24),

            const Text(
              'CHOPPER INTERCEPTOR IMPLEMENTATION CODE',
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
                '// Add ChopperApiLoggerInterceptor to the Chopper Client builder:\n'
                'final chopper = ChopperClient(\n'
                '  baseUrl: "https://api.mycorp.com",\n'
                '  interceptors: [ChopperApiLoggerInterceptor()],\n'
                ');',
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
