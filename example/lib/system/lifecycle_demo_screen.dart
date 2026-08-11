import 'package:flutter/material.dart';
import 'package:api_network_logger/api_network_logger.dart';
import '../../shared/demo_scaffold.dart';

class LifecycleDemoScreen extends StatefulWidget {
  const LifecycleDemoScreen({super.key});

  @override
  State<LifecycleDemoScreen> createState() => _LifecycleDemoScreenState();
}

class _LifecycleDemoScreenState extends State<LifecycleDemoScreen> with WidgetsBindingObserver {
  AppLifecycleState _lastLifecycleState = AppLifecycleState.resumed;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    setState(() => _lastLifecycleState = state);
    if (mounted) {
      showDemoSnackbar(context, 'lifecycle_transition_${state.name}');
    }
  }

  @override
  Widget build(BuildContext context) {
    return DemoScaffold(
      title: 'App Lifecycle Observer',
      sourceTag: 'lifecycle',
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
                    const Text('ACTIVE LIFECYCLE STATE', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.black45, letterSpacing: 1.1)),
                    const SizedBox(height: 16),
                    Text(
                      _lastLifecycleState.toString().split('.').last.toUpperCase(),
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Color(0xFF2CAC5C)),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Press your phone\'s Home Button to send the app to the background, and open it again. Our WidgetsBindingObserver intercepts the lifecycle changes and writes them as trace records.',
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
