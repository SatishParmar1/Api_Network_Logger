import 'package:flutter/material.dart';
import 'package:api_network_logger/api_network_logger.dart';
import '../../shared/demo_scaffold.dart';

class RetentionDemoScreen extends StatefulWidget {
  const RetentionDemoScreen({super.key});

  @override
  State<RetentionDemoScreen> createState() => _RetentionDemoScreenState();
}

class _RetentionDemoScreenState extends State<RetentionDemoScreen> {
  String _selectedPreset = '3 Days';
  String _consoleOutput = 'Modify preset and tap "Force Purge Now" to run database vacuum purges.';

  final Map<String, Duration> _presets = {
    '1 Hour': const Duration(hours: 1),
    '12 Hours': const Duration(hours: 12),
    '3 Days': const Duration(days: 3),
    '7 Days': const Duration(days: 7),
    '14 Days': const Duration(days: 14),
    '30 Days (One Month)': const Duration(days: 30),
  };

  void _forcePurge() async {
    final duration = _presets[_selectedPreset] ?? const Duration(days: 30);
    final cutoff = DateTime.now().subtract(duration);
    
    _log('Force Purging logs older than: ${cutoff.toIso8601String()}');
    await ApiLogger.instance.storage.deleteOlderThan(cutoff);
    _log('DATABASE CLEANUP AND VACUUM COMPLETED successfully.');
    if (mounted) showDemoSnackbar(context, 'retention_purge_run');
  }

  void _log(String msg) {
    if (!mounted) return;
    setState(() {
      _consoleOutput = '[${DateTime.now().toIso8601String().split('T').last.substring(0, 8)}] $msg\n$_consoleOutput';
    });
  }

  @override
  Widget build(BuildContext context) {
    return DemoScaffold(
      title: 'Retention Policy Control',
      sourceTag: 'system_log',
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Settings card
            Card(
              elevation: 0,
              color: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: Colors.black12)),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    const Text('SELECT LOG RETENTION TIMEOUT', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.black45, letterSpacing: 1.1)),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: _selectedPreset,
                      decoration: const InputDecoration(border: OutlineInputBorder()),
                      items: _presets.keys.map((key) {
                        return DropdownMenuItem<String>(
                          value: key,
                          child: Text(key, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                        );
                      }).toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setState(() => _selectedPreset = val);
                          _log('Retention Preset selected: $val');
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Any logs, transition records, or system traces older than the selected retention period are automatically removed by background garbage vacuum threads.',
                      style: TextStyle(fontSize: 11, color: Colors.black54, height: 1.4),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),

            ElevatedButton.icon(
              icon: const Icon(Icons.cleaning_services_rounded),
              label: const Text('Force Purge Database Now', style: TextStyle(fontWeight: FontWeight.bold)),
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFEF4444), foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 14)),
              onPressed: _forcePurge,
            ),
            const SizedBox(height: 24),

            const Text(
              'RETENTION VACUUM PROCESS OUTPUT',
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.black54, letterSpacing: 1.1),
            ),
            const SizedBox(height: 8),
            Container(
              height: 160,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF0F172A),
                borderRadius: BorderRadius.circular(16),
              ),
              child: SelectableText(
                _consoleOutput,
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
