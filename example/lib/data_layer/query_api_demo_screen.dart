import 'package:flutter/material.dart';
import 'package:api_network_logger/api_network_logger.dart';
import '../../shared/demo_scaffold.dart';

class QueryApiDemoScreen extends StatefulWidget {
  const QueryApiDemoScreen({super.key});

  @override
  State<QueryApiDemoScreen> createState() => _QueryApiDemoScreenState();
}

class _QueryApiDemoScreenState extends State<QueryApiDemoScreen> {
  String _selectedMethod = 'All';
  String _searchQuery = '';
  double _minDuration = 0;
  bool _errorsOnly = false;
  List<ApiLogEntry> _queriedLogs = [];
  bool _isQuerying = false;

  Future<void> _executeQuery() async {
    setState(() => _isQuerying = true);
    try {
      final logs = await ApiLogger.instance.getApiLogs(
        method: _selectedMethod == 'All' ? null : _selectedMethod,
        searchQuery: _searchQuery.trim().isEmpty ? null : _searchQuery.trim(),
        minDurationMs: _minDuration > 0 ? _minDuration.round() : null,
        hasError: _errorsOnly ? true : null,
        limit: 20,
      );
      if (!mounted) return;
      setState(() => _queriedLogs = logs);
      showDemoSnackbar(context, 'query_api_run');
    } catch (e) {
      debugPrint('[QueryApiDemoScreen] Query error: $e');
    } finally {
      if (mounted) setState(() => _isQuerying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return DemoScaffold(
      title: 'Query Builder API',
      sourceTag: 'api_log',
      child: Column(
        children: [
          // Filter Form Card
          Container(
            padding: const EdgeInsets.all(16),
            color: Colors.white,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    // Method select
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: _selectedMethod,
                        decoration: const InputDecoration(labelText: 'Method', border: OutlineInputBorder(), contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8)),
                        items: ['All', 'GET', 'POST', 'PUT', 'DELETE'].map((val) {
                          return DropdownMenuItem<String>(value: val, child: Text(val, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)));
                        }).toList(),
                        onChanged: (val) {
                          if (val != null) setState(() => _selectedMethod = val);
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    // Errors toggle
                    Row(
                      children: [
                        const Text('Errors Only:', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.black54)),
                        Switch.adaptive(
                          value: _errorsOnly,
                          activeColor: const Color(0xFF2CAC5C),
                          onChanged: (val) => setState(() => _errorsOnly = val),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Search field
                TextField(
                  style: const TextStyle(fontSize: 13),
                  onChanged: (val) => setState(() => _searchQuery = val),
                  decoration: const InputDecoration(
                    labelText: 'Text Search (URL / Body Content)',
                    border: OutlineInputBorder(),
                    contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    prefixIcon: Icon(Icons.search_rounded, size: 18),
                  ),
                ),
                const SizedBox(height: 12),

                // Duration slider
                Row(
                  children: [
                    Text('Min Duration: ${_minDuration.round()}ms', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.black54)),
                    Expanded(
                      child: Slider(
                        value: _minDuration,
                        min: 0,
                        max: 1000,
                        activeColor: const Color(0xFF2CAC5C),
                        inactiveColor: const Color(0xFFF1F5F9),
                        onChanged: (val) => setState(() => _minDuration = val),
                      ),
                    ),
                  ],
                ),

                ElevatedButton.icon(
                  icon: const Icon(Icons.search_rounded),
                  label: const Text('Execute Query API', style: TextStyle(fontWeight: FontWeight.bold)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2CAC5C),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: _executeQuery,
                ),
              ],
            ),
          ),

          // Output list
          Expanded(
            child: _isQuerying
                ? const Center(child: CircularProgressIndicator(color: Color(0xFF2CAC5C)))
                : _queriedLogs.isEmpty
                    ? const Center(child: Text('No logs match query criteria.', style: TextStyle(color: Colors.black38, fontSize: 13, fontWeight: FontWeight.bold)))
                    : ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: _queriedLogs.length,
                        itemBuilder: (context, index) {
                          final log = _queriedLogs[index];
                          final isErr = log.error != null || (log.statusCode != null && log.statusCode! >= 400);

                          return Card(
                            elevation: 0,
                            margin: const EdgeInsets.only(bottom: 8),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: isErr ? Colors.red.shade100 : Colors.black12)),
                            child: ListTile(
                              dense: true,
                              title: Text(log.url, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, fontFamily: 'monospace'), maxLines: 1, overflow: TextOverflow.ellipsis),
                              subtitle: Text('Method: ${log.method} • Status: ${log.statusCode ?? "ERR"} • Duration: ${log.durationMs}ms', style: const TextStyle(fontSize: 11)),
                              trailing: Icon(Icons.arrow_forward_ios_rounded, size: 12, color: isErr ? Colors.red : Colors.green),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
