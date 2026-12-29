import 'package:flutter/material.dart';
import 'package:api_network_logger/api_network_logger.dart';
import '../shared/adapters_registry.dart';
import '../../shared/demo_scaffold.dart';

class WorkmanagerDemoScreen extends StatefulWidget {
  const WorkmanagerDemoScreen({super.key});

  @override
  State<WorkmanagerDemoScreen> createState() => _WorkmanagerDemoScreenState();
}

class _WorkmanagerDemoScreenState extends State<WorkmanagerDemoScreen> {
  final List<String> _taskConsole = [];

  void _runSimulatedTask(bool shouldSucceed) async {
    const taskName = 'sync_tractal_ledger_records';
    const uniqueId = 'task_seq_11482';

    _log('Workmanager: Enqueuing periodic task "$taskName" (ID: $uniqueId)...');
    ApiLoggerWorkmanager.logTaskStart(uniqueId, taskName);
    if (mounted) showDemoSnackbar(context, 'workmanager_task_started');

    await Future.delayed(const Duration(milliseconds: 600));

    if (shouldSucceed) {
      _log('Workmanager: Task "$taskName" COMPLETED with success state.');
      ApiLoggerWorkmanager.logTaskSuccess(uniqueId, taskName);
      if (mounted) showDemoSnackbar(context, 'workmanager_task_success');
    } else {
      _log('Workmanager: Task "$taskName" FAILED (IOException: Gateway connection timeout).');
      ApiLoggerWorkmanager.logTaskFailure(uniqueId, taskName, 'IOException: Gateway connection timeout');
      if (mounted) showDemoSnackbar(context, 'workmanager_task_failed');
    }
  }

  void _log(String msg) {
    if (!mounted) return;
    setState(() {
      _taskConsole.add('[${DateTime.now().toIso8601String().split('T').last.substring(0, 8)}] $msg');
    });
  }

  @override
  Widget build(BuildContext context) {
    return DemoScaffold(
      title: 'Background Tasks (workmanager)',
      sourceTag: 'workmanager',
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2CAC5C), foregroundColor: Colors.white),
                    onPressed: () => _runSimulatedTask(true),
                    child: const Text('Simulate Success Task'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFEF4444), foregroundColor: Colors.white),
                    onPressed: () => _runSimulatedTask(false),
                    child: const Text('Simulate Failed Task'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),

            const Text(
              'LIVE SYSTEM TASK LOGGER CONSOLE',
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.black54, letterSpacing: 1.1),
            ),
            const SizedBox(height: 8),
            Container(
              height: 200,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF0F172A),
                borderRadius: BorderRadius.circular(16),
              ),
              child: _taskConsole.isEmpty
                  ? const Center(child: Text('Tap buttons to simulate Workmanager periodic background executions.', style: TextStyle(color: Colors.white30, fontSize: 11)))
                  : ListView.builder(
                      itemCount: _taskConsole.length,
                      itemBuilder: (context, index) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 6.0),
                          child: Text(
                            _taskConsole[index],
                            style: const TextStyle(fontFamily: 'monospace', fontSize: 11, color: Color(0xFF38BDF8)),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
