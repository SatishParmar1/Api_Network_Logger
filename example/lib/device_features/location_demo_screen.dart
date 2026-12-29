import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:api_network_logger/api_network_logger.dart';
import '../shared/adapters_registry.dart';
import '../../shared/demo_scaffold.dart';

class LocationDemoScreen extends StatefulWidget {
  const LocationDemoScreen({super.key});

  @override
  State<LocationDemoScreen> createState() => _LocationDemoScreenState();
}

class _LocationDemoScreenState extends State<LocationDemoScreen> {
  bool _optInCoords = false;
  String _onScreenResult = 'Toggle opt-in coordinates and tap "Get Location" to record geofetch diagnostics.';

  Future<void> _fetchLocation() async {
    setState(() => _onScreenResult = 'Checking geofetch context...');
    try {
      await ApiLoggerLocation.logLocationFetch(optInCoords: _optInCoords);
      final permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
        if (!mounted) return;
        setState(() => _onScreenResult = 'LOCATION FETCH FAILED (Permission Denied):\n$permission');
        showDemoSnackbar(context, 'location_permission_denied');
        return;
      }

      final pos = await Geolocator.getCurrentPosition();
      if (!mounted) return;
      setState(() {
        _onScreenResult = 'LOCATION FETCH SUCCESS:\n'
            'Permission: ${permission.name}\n'
            'Coordinates: ${_optInCoords ? "Lat: ${pos.latitude} • Lng: ${pos.longitude}" : "[OPTED_OUT_COORDS_MASKED]"}\n'
            'Accuracy: ${pos.accuracy.toStringAsFixed(1)} meters';
      });
      showDemoSnackbar(context, 'location_fetched');
    } catch (e) {
      if (!mounted) return;
      setState(() => _onScreenResult = 'LOCATION FETCH EXCEPTION:\n$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return DemoScaffold(
      title: 'Geolocator Diagnostics',
      sourceTag: 'location',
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
              child: SwitchListTile(
                title: const Text('Log Precise Coordinates', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                subtitle: const Text('Toggles whether latitude and longitude are recorded in SQLite', style: TextStyle(fontSize: 10)),
                value: _optInCoords,
                activeColor: const Color(0xFF2CAC5C),
                onChanged: (val) => setState(() => _optInCoords = val),
              ),
            ),
            const SizedBox(height: 12),

            ElevatedButton.icon(
              icon: const Icon(Icons.my_location_rounded),
              label: const Text('Query Current Location', style: TextStyle(fontWeight: FontWeight.bold)),
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2CAC5C), foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 14)),
              onPressed: _fetchLocation,
            ),
            const SizedBox(height: 24),

            const Text(
              'LOCATION PRIVACY COMPLIANCE SCHEMA',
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
                '// GDPR & ISO Privacy Compliance:\n'
                '// NEVER pop permission requests automatically upon boot.\n'
                '// Mask coordinates with "[OPTED_OUT]" by default unless explicitly allowed.',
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
