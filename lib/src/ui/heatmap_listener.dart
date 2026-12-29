import 'package:flutter/widgets.dart';
import '../api_logger_base.dart';
import 'console_visibility.dart';

/// Wraps your main application (e.g. at the root of MaterialApp) to capture and record user pointer tap
/// events programmatically into the local heatmap database.
class HeatmapListener extends StatelessWidget {
  final Widget child;
  const HeatmapListener({required this.child, super.key});

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (event) {
        if (isConsoleOpen) return;
        try {
          ApiLogger.instance.logHeatmapEvent(
            x: event.position.dx,
            y: event.position.dy,
            screenWidth: MediaQuery.of(context).size.width,
            screenHeight: MediaQuery.of(context).size.height,
            route: ApiLogger.instance.currentRoute, // Active captured route name
            timestamp: DateTime.now(),
          );
        } catch (e) {
          debugPrint('[HeatmapListener] Failed to log tap event: $e');
        }
      },
      child: child,
    );
  }
}
