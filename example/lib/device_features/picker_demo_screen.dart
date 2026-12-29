import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:api_network_logger/api_network_logger.dart';
import '../../shared/demo_scaffold.dart';

class PickerDemoScreen extends StatefulWidget {
  const PickerDemoScreen({super.key});

  @override
  State<PickerDemoScreen> createState() => _PickerDemoScreenState();
}

class _PickerDemoScreenState extends State<PickerDemoScreen> {
  String _onScreenResult = 'Tap buttons to pick file/image assets and log metadata only.';

  Future<void> _pickImage() async {
    // Proves image_picker logs metadata only, never raw bytes
    try {
      final picker = ImagePicker();
      final file = await picker.pickImage(source: ImageSource.gallery);
      if (file != null) {
        ApiLogger.instance.logSystemTrace('picker', {
          'type': 'image',
          'status': 'selected',
          'file_name': file.name,
          'path': file.path,
          'timestamp': DateTime.now().toIso8601String(),
        });
        if (!mounted) return;
        setState(() => _onScreenResult = 'IMAGE PICKED SUCCESSFULLY:\nName: ${file.name}\nPath: ${file.path}');
        showDemoSnackbar(context, 'picker_image_metadata');
      } else {
        ApiLogger.instance.logSystemTrace('picker', {
          'type': 'image',
          'status': 'cancelled',
          'timestamp': DateTime.now().toIso8601String(),
        });
        if (!mounted) return;
        setState(() => _onScreenResult = 'IMAGE PICKER CANCELLED.');
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _onScreenResult = 'IMAGE PICKER ERROR:\n$e');
    }
  }

  Future<void> _pickFile() async {
    try {
      _logToScreen('Simulating File Picker selection...');
      await Future.delayed(const Duration(milliseconds: 300));
      
      final meta = {
        'name': 'tractal_sync_ledger.csv',
        'size': 45820,
        'extension': 'csv',
      };
      ApiLogger.instance.logSystemTrace('picker', {
        'type': 'file',
        'status': 'selected',
        'count': 1,
        'files': [meta],
        'timestamp': DateTime.now().toIso8601String(),
      });
      if (!mounted) return;
      setState(() => _onScreenResult = 'FILE SELECTED SUCCESSFULLY:\nName: tractal_sync_ledger.csv\nSize: 45820 bytes\nExtension: csv');
      showDemoSnackbar(context, 'picker_file_metadata');
    } catch (e) {
      if (!mounted) return;
      setState(() => _onScreenResult = 'FILE PICKER ERROR:\n$e');
    }
  }

  void _logToScreen(String msg) {
    setState(() => _onScreenResult = msg);
  }

  @override
  Widget build(BuildContext context) {
    return DemoScaffold(
      title: 'Picker Metadata Logger',
      sourceTag: 'picker',
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    icon: const Icon(Icons.image_rounded),
                    label: const Text('Pick Image'),
                    style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2563EB), foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 14)),
                    onPressed: _pickImage,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton.icon(
                    icon: const Icon(Icons.attach_file_rounded),
                    label: const Text('Pick File'),
                    style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF10B981), foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 14)),
                    onPressed: _pickFile,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),

            const Text(
              'PICKER METADATA SECURITY PRINCIPLE',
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
                '// NEVER store raw file contents, byte buffers, or cached photos in SQLite.\n'
                '// Log ONLY the name, file dimensions, file size, and extension headers.',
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
