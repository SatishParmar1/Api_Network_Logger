import 'dart:async';
import 'package:flutter/material.dart';
import 'package:api_network_logger/api_network_logger.dart';
import '../../shared/demo_scaffold.dart';

class WebSocketDemoScreen extends StatefulWidget {
  const WebSocketDemoScreen({super.key});

  @override
  State<WebSocketDemoScreen> createState() => _WebSocketDemoScreenState();
}

class _WebSocketDemoScreenState extends State<WebSocketDemoScreen> {
  final List<String> _consoleLogs = [];
  bool _isConnected = false;

  void _logToScreen(String msg) {
    if (mounted) {
      setState(() => _consoleLogs.add('[${DateTime.now().toIso8601String().split('T').last.substring(0, 8)}] $msg'));
    }
  }

  void _connect() {
    setState(() {
      _isConnected = true;
      _consoleLogs.clear();
    });
    _logToScreen('Connecting to wss://echo.websocket.org...');
    ApiLogger.instance.logSystemTrace('ws_connection', {
      'status': 'connected',
      'url': 'wss://echo.websocket.org',
      'timestamp': DateTime.now().toIso8601String(),
    });
    _logToScreen('CONNECTED successfully!');
    showDemoSnackbar(context, 'ws_connected');
  }

  void _disconnect() {
    if (!_isConnected) return;
    setState(() => _isConnected = false);
    _logToScreen('Disconnecting socket...');
    ApiLogger.instance.logSystemTrace('ws_connection', {
      'status': 'disconnected',
      'url': 'wss://echo.websocket.org',
      'timestamp': DateTime.now().toIso8601String(),
    });
    _logToScreen('DISCONNECTED.');
    showDemoSnackbar(context, 'ws_disconnected');
  }

  void _sendFrame() {
    if (!_isConnected) {
      _logToScreen('Error: Must connect first!');
      return;
    }
    const payload = '{"event": "ping", "client_tx_id": 9982}';
    _logToScreen('TX Frame ->: $payload');
    ApiLogger.instance.logSystemTrace('ws_frame_out', {
      'channel': 'wss://echo.websocket.org',
      'direction': 'OUTGOING',
      'payload': payload,
      'timestamp': DateTime.now().toIso8601String(),
    });
    showDemoSnackbar(context, 'ws_frame_tx');

    // Simulate echo response in 300ms
    Future.delayed(const Duration(milliseconds: 300), () {
      if (mounted && _isConnected) {
        const reply = '{"event": "pong", "client_tx_id": 9982, "status": "alive"}';
        _logToScreen('RX Frame <-: $reply');
        ApiLogger.instance.logSystemTrace('ws_frame_in', {
          'channel': 'wss://echo.websocket.org',
          'direction': 'INCOMING',
          'payload': reply,
          'timestamp': DateTime.now().toIso8601String(),
        });
        showDemoSnackbar(context, 'ws_frame_rx');
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return DemoScaffold(
      title: 'WebSockets Frame Logger',
      sourceTag: 'ws_frame',
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Controls
            Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _isConnected ? Colors.redAccent : const Color(0xFF2CAC5C),
                      foregroundColor: Colors.white,
                    ),
                    onPressed: _isConnected ? _disconnect : _connect,
                    child: Text(_isConnected ? 'Disconnect' : 'Connect Socket'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2563EB), foregroundColor: Colors.white),
                    onPressed: _sendFrame,
                    child: const Text('Send Message'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),

            // Live console
            const Text(
              'LIVE SOCKET FRAME LOGGER CONSOLE',
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.black54, letterSpacing: 1.1),
            ),
            const SizedBox(height: 8),
            Container(
              height: 200,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF0F172A),
                borderRadius: BorderRadius.circular(16),
              ),
              child: _consoleLogs.isEmpty
                  ? const Center(child: Text('Tap Connect to start socket diagnostics.', style: TextStyle(color: Colors.white30, fontSize: 11)))
                  : ListView.builder(
                      itemCount: _consoleLogs.length,
                      itemBuilder: (context, index) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 6.0),
                          child: Text(
                            _consoleLogs[index],
                            style: const TextStyle(fontFamily: 'monospace', fontSize: 11, color: Color(0xFF10B981)),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
