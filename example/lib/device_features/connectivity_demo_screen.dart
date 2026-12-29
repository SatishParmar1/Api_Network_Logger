import 'dart:async';
import 'package:flutter/material.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:api_network_logger/api_network_logger.dart';
import '../../shared/demo_scaffold.dart';

class ConnectivityDemoScreen extends StatefulWidget {
  const ConnectivityDemoScreen({super.key});

  @override
  State<ConnectivityDemoScreen> createState() => _ConnectivityDemoScreenState();
}

class _ConnectivityDemoScreenState extends State<ConnectivityDemoScreen> {
  String _currentStatus = 'Checking network state...';
  StreamSubscription<List<ConnectivityResult>>? _subscription;

  @override
  void initState() {
    super.initState();
    _checkInitial();
    _subscription = Connectivity().onConnectivityChanged.listen((results) {
      _updateStatus(results);
    });
  }

  Future<void> _checkInitial() async {
    final results = await Connectivity().checkConnectivity();
    if (mounted) _updateStatus(results);
  }

  void _updateStatus(List<ConnectivityResult> results) {
    if (results.isEmpty || results.contains(ConnectivityResult.none)) {
      setState(() => _currentStatus = 'OFFLINE — Connection Disrupted');
      ApiLogger.instance.logOfflineEvent(true);
    } else {
      final names = results.map((r) => r.name.toUpperCase()).join(', ');
      setState(() => _currentStatus = 'ONLINE — Active Interface: $names');
      ApiLogger.instance.logOfflineEvent(false);
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DemoScaffold(
      title: 'Connectivity Diagnostics',
      sourceTag: 'connectivity',
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              elevation: 0,
              color: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: Colors.black12)),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    const Text('NETWORK INTERFACE STATUS', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.black45, letterSpacing: 1.1)),
                    const SizedBox(height: 16),
                    Text(
                      _currentStatus,
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Color(0xFF0F172A)),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Toggle Airplane Mode or disrupt internet settings to watch our dynamic adapters automatically intercept connection state shifts.',
                      style: TextStyle(fontSize: 10.5, color: Colors.black45, height: 1.4),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
