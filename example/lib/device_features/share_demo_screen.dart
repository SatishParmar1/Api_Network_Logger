import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:api_network_logger/api_network_logger.dart';
import '../shared/adapters_registry.dart';
import '../../shared/demo_scaffold.dart';

class ShareDemoScreen extends StatefulWidget {
  const ShareDemoScreen({super.key});

  @override
  State<ShareDemoScreen> createState() => _ShareDemoScreenState();
}

class _ShareDemoScreenState extends State<ShareDemoScreen> {
  final _textController = TextEditingController(text: 'Tractal Solutions DevConsole is awesome!');
  String _onScreenResult = 'Modify content and tap buttons to trigger system share sheets.';

  Future<void> _shareText() async {
    final text = _textController.text;
    _log('Triggering Share.share() with body content: $text');
    try {
      await Share.share(text, subject: 'Diagnostic Share');
      ApiLoggerShare.logShareText(text, subject: 'Diagnostic Share');
      if (mounted) showDemoSnackbar(context, 'share_text_metadata');
    } catch (e) {
      _log('Share Error: $e');
    }
  }

  void _log(String msg) {
    if (!mounted) return;
    setState(() => _onScreenResult = msg);
  }

  @override
  Widget build(BuildContext context) {
    return DemoScaffold(
      title: 'Share Metadata Logger',
      sourceTag: 'share',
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
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    const Text('CONTENT TO SHARE OUT', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.black45, letterSpacing: 1.1)),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _textController,
                      maxLines: 3,
                      decoration: const InputDecoration(border: OutlineInputBorder()),
                      style: const TextStyle(fontSize: 13),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),

            ElevatedButton.icon(
              icon: const Icon(Icons.share_rounded),
              label: const Text('Share Text Content', style: TextStyle(fontWeight: FontWeight.bold)),
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2563EB), foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 14)),
              onPressed: _shareText,
            ),
            const SizedBox(height: 24),

            const Text(
              'SHARE METADATA SECURITY PRINCIPLE',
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
                '// Secure Logging Compliance:\n'
                '// Log ONLY share event types, text previews, and shared file metadata.\n'
                '// NEVER cache or store raw shared binaries on disk storage.',
                style: TextStyle(fontFamily: 'monospace', fontSize: 10.5, color: Colors.greenAccent),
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
