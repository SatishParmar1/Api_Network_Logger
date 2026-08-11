import 'package:flutter/material.dart';
import 'package:api_network_logger/api_network_logger.dart';
import '../../shared/demo_scaffold.dart';

class ManualLoggingDemoScreen extends StatefulWidget {
  const ManualLoggingDemoScreen({super.key});

  @override
  State<ManualLoggingDemoScreen> createState() => _ManualLoggingDemoScreenState();
}

class _ManualLoggingDemoScreenState extends State<ManualLoggingDemoScreen> {
  String _onScreenResult = 'Logs arbitrary manual API call payloads directly with no interceptors.';

  Future<void> _triggerSuccess() async {
    setState(() => _onScreenResult = 'Firing manual custom raw socket success...');
    final stopwatch = Stopwatch()..start();
    await Future.delayed(const Duration(milliseconds: 200));
    stopwatch.stop();

    await ApiLogger.instance.logApi(
      ApiLogEntry(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        method: 'POST',
        url: 'raw_socket://192.168.1.4:9000/ledger_stream',
        requestHeaders: {'Content-Type': 'application/octet-stream', 'X-Raw-Socket': 'true'},
        requestBody: '[Raw Binary Packet Frame Stream: 128 bytes]',
        statusCode: 200,
        responseBody: '{"sync_status": "synced", "items_processed": 14}',
        durationMs: stopwatch.elapsedMilliseconds,
        timestamp: DateTime.now(),
      ),
    );

    setState(() => _onScreenResult = 'MANUAL SOCKET SUCCESS (Logged Directly):\n{"sync_status": "synced", "items_processed": 14}');
    if (mounted) showDemoSnackbar(context, 'manual_socket_success');
  }

  Future<void> _triggerFailure() async {
    setState(() => _onScreenResult = 'Firing manual custom raw socket failure...');
    final stopwatch = Stopwatch()..start();
    await Future.delayed(const Duration(milliseconds: 150));
    stopwatch.stop();

    await ApiLogger.instance.logApi(
      ApiLogEntry(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        method: 'POST',
        url: 'raw_socket://192.168.1.4:9000/ledger_stream',
        requestHeaders: {},
        requestBody: '[Raw Binary Packet Frame Stream: 128 bytes]',
        error: 'SocketException: Connection refused (OS Error: 111)',
        durationMs: stopwatch.elapsedMilliseconds,
        timestamp: DateTime.now(),
      ),
    );

    setState(() => _onScreenResult = 'MANUAL SOCKET EXCEPTION (Logged Directly):\nSocketException: Connection refused (OS Error: 111)');
    if (mounted) showDemoSnackbar(context, 'manual_socket_failure');
  }

  @override
  Widget build(BuildContext context) {
    return DemoScaffold(
      title: 'Manual Api Fallback',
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
                    style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2CAC5C), foregroundColor: Colors.white),
                    onPressed: _triggerSuccess,
                    child: const Text('Log Raw Success'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFEF4444), foregroundColor: Colors.white),
                    onPressed: _triggerFailure,
                    child: const Text('Log Raw Failure'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),

            const Text(
              'DIRECT INGESTION CODE IMPLEMENTATION',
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
                '// Directly ingest raw socket / custom clients payloads:\n'
                'ApiLogger.instance.logApi(\n'
                '  ApiLogEntry(\n'
                '    id: UniqueKey().toString(),\n'
                '    method: "POST",\n'
                '    url: "raw_socket://192.168.1.4:9000",\n'
                '    statusCode: 200,\n'
                '    responseBody: "...",\n'
                '    durationMs: stopwatch.elapsedMilliseconds,\n'
                '    timestamp: DateTime.now(),\n'
                '  ),\n'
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
