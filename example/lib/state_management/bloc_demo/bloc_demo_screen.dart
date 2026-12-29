import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:api_network_logger/api_network_logger.dart';
import '../../shared/demo_scaffold.dart';
import 'counter_bloc.dart';

class BlocDemoScreen extends StatefulWidget {
  const BlocDemoScreen({super.key});

  @override
  State<BlocDemoScreen> createState() => _BlocDemoScreenState();
}

class _BlocDemoScreenState extends State<BlocDemoScreen> {
  List<Map<String, dynamic>> _breadcrumbs = [];

  @override
  void initState() {
    super.initState();
    _refreshBreadcrumbs();
  }

  Future<void> _refreshBreadcrumbs() async {
    final trail = await ApiLogger.instance.getBreadcrumbTrail(limit: 5);
    if (mounted) {
      setState(() => _breadcrumbs = trail);
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => CounterBloc(),
      child: DemoScaffold(
        title: 'Bloc State Observer',
        sourceTag: 'bloc',
        child: Builder(
          builder: (context) {
            return SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Status card
                  Card(
                    elevation: 0,
                    color: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: const BorderSide(color: Colors.black12),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        children: [
                          const Text(
                            'BLOC COUNTER STATE',
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.black45, letterSpacing: 1.1),
                          ),
                          const SizedBox(height: 12),
                          BlocBuilder<CounterBloc, int>(
                            builder: (context, state) {
                              return Text(
                                '$state',
                                style: const TextStyle(fontSize: 48, fontWeight: FontWeight.w900, color: Color(0xFF2CAC5C)),
                              );
                            },
                          ),
                          const SizedBox(height: 16),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.remove_rounded),
                                style: IconButton.styleFrom(
                                  backgroundColor: const Color(0xFFF1F5F9),
                                  foregroundColor: Colors.black,
                                ),
                                onPressed: () {
                                  context.read<CounterBloc>().add(DecrementEvent());
                                  showDemoSnackbar(context, 'bloc_decrement');
                                  Future.delayed(const Duration(milliseconds: 100), _refreshBreadcrumbs);
                                },
                              ),
                              const SizedBox(width: 24),
                              IconButton(
                                icon: const Icon(Icons.add_rounded),
                                style: IconButton.styleFrom(
                                  backgroundColor: const Color(0xFF2CAC5C),
                                  foregroundColor: Colors.white,
                                ),
                                onPressed: () {
                                  context.read<CounterBloc>().add(IncrementEvent());
                                  showDemoSnackbar(context, 'bloc_increment');
                                  Future.delayed(const Duration(milliseconds: 100), _refreshBreadcrumbs);
                                },
                              ),
                            ],
                          )
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Crash trigger card
                  Card(
                    elevation: 0,
                    color: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: const BorderSide(color: Colors.black12),
                    ),
                    child: InkWell(
                      onTap: () {
                        // The bloc throws later, so ApiLoggerBlocObserver catches it, not this method
                        context.read<CounterBloc>().add(ErrorEvent());
                        showDemoSnackbar(context, 'bloc_error');
                        Future.delayed(const Duration(milliseconds: 100), _refreshBreadcrumbs);
                      },
                      borderRadius: BorderRadius.circular(16),
                      child: const Padding(
                        padding: EdgeInsets.all(16),
                        child: Row(
                          children: [
                            Icon(Icons.bug_report_rounded, color: Colors.redAccent),
                            SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('Simulate Bloc Error', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.redAccent)),
                                  SizedBox(height: 2),
                                  Text('Dispatches an event that throws an error', style: TextStyle(fontSize: 10, color: Colors.black45)),
                                ],
                              ),
                            ),
                            Icon(Icons.arrow_forward_ios_rounded, size: 14, color: Colors.black26),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Breadcrumbs Panel
                  const Text(
                    'LAST 5 BREADCRUMBS TIMELINE',
                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.black54, letterSpacing: 1.1),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0F172A),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: _breadcrumbs.isEmpty
                        ? const Center(
                            child: Text('No breadcrumbs recorded yet.', style: TextStyle(color: Colors.white30, fontSize: 11)),
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: _breadcrumbs.map((b) {
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 8.0),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('[${b['type']}] ', style: const TextStyle(fontFamily: 'monospace', fontSize: 10, color: Color(0xFF2CAC5C), fontWeight: FontWeight.bold)),
                                    Expanded(
                                      child: Text(
                                        '${b['title']} - ${b['subtitle']}',
                                        style: const TextStyle(fontSize: 10, color: Colors.white70),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }).toList(),
                          ),
                  ),
                ],
              ),
            );
          }
        ),
      ),
    );
  }
}
