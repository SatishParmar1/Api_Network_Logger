import 'package:flutter/material.dart';
import '../../shared/demo_scaffold.dart';

class HeatmapDemoScreen extends StatefulWidget {
  const HeatmapDemoScreen({super.key});

  @override
  State<HeatmapDemoScreen> createState() => _HeatmapDemoScreenState();
}

class _HeatmapDemoScreenState extends State<HeatmapDemoScreen> {
  @override
  Widget build(BuildContext context) {
    return DemoScaffold(
      title: 'Heatmap Pointer Test',
      sourceTag: 'heatmap',
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'TAP DIAGNOSTICS TEST BOARD',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.black45, letterSpacing: 1.1),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            const Text(
              'Every single tap gesture you perform on this screen will be registered proportionally by HeatmapListener. Open the developer overlay console afterwards to see the visual tap map plots!',
              style: TextStyle(fontSize: 11, color: Colors.black54, height: 1.4),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 32),

            // Tap targets grid
            Expanded(
              child: GridView.count(
                crossAxisCount: 2,
                crossAxisSpacing: 16,
                mainAxisSpacing: 16,
                children: [
                  _buildTapTarget('TARGET ALPHA', Colors.blue, 'target_alpha'),
                  _buildTapTarget('TARGET BETA', Colors.purple, 'target_beta'),
                  _buildTapTarget('TARGET GAMMA', Colors.orange, 'target_gamma'),
                  _buildTapTarget('TARGET DELTA', Colors.red, 'target_delta'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTapTarget(String name, Color color, String tag) {
    return InkWell(
      onTap: () {
        showDemoSnackbar(context, tag);
      },
      borderRadius: BorderRadius.circular(16),
      child: Container(
        decoration: BoxDecoration(
          color: color.withAlpha(20),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withAlpha(80), width: 1.5),
        ),
        child: Center(
          child: Text(
            name,
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: color),
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }
}
