import 'dart:async';
import 'package:flutter/material.dart';
import 'package:api_network_logger/api_network_logger.dart';
import '../../shared/demo_scaffold.dart';
import '../../shared/simulated_error.dart';

class CrashDemoScreen extends StatefulWidget {
  const CrashDemoScreen({super.key});

  @override
  State<CrashDemoScreen> createState() => _CrashDemoScreenState();
}

class _CrashDemoScreenState extends State<CrashDemoScreen> {
  @override
  Widget build(BuildContext context) {
    return DemoScaffold(
      title: 'Crash Simulation',
      sourceTag: 'error_crash',
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: const Color(0xFFEF4444).withAlpha(15),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFFEF4444).withAlpha(40)),
                ),
                child: const Column(
                  children: [
                    Icon(Icons.warning_amber_rounded, color: Color(0xFFEF4444), size: 48),
                    SizedBox(height: 12),
                    Text(
                      'INTENTIONAL CRASH SIMULATION',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFFEF4444), letterSpacing: 1.1),
                      textAlign: TextAlign.center,
                    ),
                    SizedBox(height: 8),
                    Text(
                      'Tapping the button below throws an uncaught error. Our framework automatically intercepts this, captures a fresh battery and memory snapshot, and writes a system trace entry prior to termination.',
                      style: TextStyle(fontSize: 11, color: Colors.black54, height: 1.4),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              ElevatedButton.icon(
                icon: const Icon(Icons.flash_on_rounded),
                label: const Text('⚠️ Trigger Uncaught Exception', style: TextStyle(fontWeight: FontWeight.bold)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFEF4444),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                onPressed: () {
                  showDemoSnackbar(context, 'triggering_exception_in_1s');
                  Timer(const Duration(seconds: 1), () {
                    throw SimulatedError('Simulated uncaught exception for RAM/Battery diagnostics!');
                  });
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
