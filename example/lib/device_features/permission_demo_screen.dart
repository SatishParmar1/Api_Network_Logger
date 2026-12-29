import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:api_network_logger/api_network_logger.dart';
import '../shared/adapters_registry.dart';
import '../../shared/demo_scaffold.dart';

class PermissionDemoScreen extends StatefulWidget {
  const PermissionDemoScreen({super.key});

  @override
  State<PermissionDemoScreen> createState() => _PermissionDemoScreenState();
}

class _PermissionDemoScreenState extends State<PermissionDemoScreen> {
  String _onScreenResult = 'Tap any button to check and request standard hardware permissions.';

  Future<void> _requestPermission(Permission permission, String name) async {
    setState(() => _onScreenResult = 'Checking "$name" permission state...');
    try {
      final statusBefore = await permission.status;
      if (!mounted) return;
      _logToScreen('Initial state of "$name": ${statusBefore.name}\nRequesting permission...');

      final statusAfter = await permission.request();
      ApiLoggerPermission.logPermissionRequest(permission, statusAfter);

      if (!mounted) return;
      setState(() {
        _onScreenResult = 'PERMISSION DIALOG COMPLETED:\n'
            'Target Scope: $name\n'
            'Previous State: ${statusBefore.name}\n'
            'Result State: ${statusAfter.name}';
      });
      showDemoSnackbar(context, 'permission_logged');
    } catch (e) {
      if (!mounted) return;
      setState(() => _onScreenResult = 'PERMISSION REQUEST ERROR:\n$e');
    }
  }

  void _logToScreen(String msg) {
    setState(() => _onScreenResult = msg);
  }

  @override
  Widget build(BuildContext context) {
    return DemoScaffold(
      title: 'Permissions Logger',
      sourceTag: 'permission',
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ElevatedButton.icon(
              icon: const Icon(Icons.camera_alt_rounded),
              label: const Text('Request Camera Permission', style: TextStyle(fontWeight: FontWeight.bold)),
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2CAC5C), foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 14)),
              onPressed: () => _requestPermission(Permission.camera, 'Camera'),
            ),
            const SizedBox(height: 8),
            ElevatedButton.icon(
              icon: const Icon(Icons.notifications_active_rounded),
              label: const Text('Request Notifications Permission', style: TextStyle(fontWeight: FontWeight.bold)),
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2563EB), foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 14)),
              onPressed: () => _requestPermission(Permission.notification, 'Notifications'),
            ),
            const SizedBox(height: 8),
            ElevatedButton.icon(
              icon: const Icon(Icons.folder_shared_rounded),
              label: const Text('Request Storage Permission', style: TextStyle(fontWeight: FontWeight.bold)),
              style: ElevatedButton.styleFrom(backgroundColor: Colors.deepPurple, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 14)),
              onPressed: () => _requestPermission(Permission.storage, 'Storage'),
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
