import 'dart:async';
import 'package:flutter/material.dart';
import 'package:app_links/app_links.dart';
import 'package:api_network_logger/api_network_logger.dart';
import '../../shared/demo_scaffold.dart';

class DeepLinkDemoScreen extends StatefulWidget {
  const DeepLinkDemoScreen({super.key});

  @override
  State<DeepLinkDemoScreen> createState() => _DeepLinkDemoScreenState();
}

class _DeepLinkDemoScreenState extends State<DeepLinkDemoScreen> {
  String _lastReceivedUri = 'No deep links captured in this session yet.';
  StreamSubscription<Uri>? _subscription;

  @override
  void initState() {
    super.initState();
    _subscription = AppLinks().uriLinkStream.listen((uri) {
      if (mounted) {
        setState(() => _lastReceivedUri = uri.toString());
        showDemoSnackbar(context, 'deeplink_intercepted');
      }
    });
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DemoScaffold(
      title: 'Deep Link Diagnostics',
      sourceTag: 'deeplink',
      child: SingleChildScrollView(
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
                    const Text('TESTING DEEP LINKS MANUAL', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.black45, letterSpacing: 1.1)),
                    const SizedBox(height: 12),
                    const Text(
                      'Test deep link mapping easily by executing in your terminal:\n\n'
                      'Android:\n'
                      'adb shell am start -a android.intent.action.VIEW -d "yourapp://test"\n\n'
                      'iOS:\n'
                      'xcrun simctl openurl booted yourapp://test',
                      style: TextStyle(fontSize: 11, color: Colors.black54, height: 1.4, fontFamily: 'monospace'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),

            const Text(
              'LAST CAPTURED DEEP LINK URI',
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
                _lastReceivedUri,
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
