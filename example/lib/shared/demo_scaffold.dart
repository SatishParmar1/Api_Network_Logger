import 'package:flutter/material.dart';
import '../logs/logs_section.dart';

class DemoScaffold extends StatefulWidget {
  final String title;
  final String sourceTag;
  final Widget child;

  const DemoScaffold({
    required this.title,
    required this.sourceTag,
    required this.child,
    super.key,
  });

  @override
  State<DemoScaffold> createState() => _DemoScaffoldState();
}

class _DemoScaffoldState extends State<DemoScaffold> {
  bool _filterByThisScreenOnly = true;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      appBar: AppBar(
        title: Text(
          widget.title,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF0F172A)),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Color(0xFF0F172A), size: 18),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.bug_report_rounded, color: Color(0xFF2CAC5C)),
            tooltip: 'View Screen Logs',
            onPressed: _navigateToLogs,
          ),
        ],
      ),
      body: Column(
        children: [
          // Filter Toggle Bar
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            color: Colors.white,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Expanded(
                  child: Text(
                    'Log filtering scopes:',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF64748B)),
                  ),
                ),
                const SizedBox(width: 8),
                Row(
                  children: [
                    ChoiceChip(
                      label: const Text('This Screen'),
                      selected: _filterByThisScreenOnly,
                      selectedColor: const Color(0xFF2CAC5C).withAlpha(30),
                      labelStyle: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: _filterByThisScreenOnly ? const Color(0xFF2CAC5C) : const Color(0xFF64748B),
                      ),
                      onSelected: (selected) {
                        setState(() => _filterByThisScreenOnly = true);
                      },
                    ),
                    const SizedBox(width: 8),
                    ChoiceChip(
                      label: const Text('Show All'),
                      selected: !_filterByThisScreenOnly,
                      selectedColor: const Color(0xFF2CAC5C).withAlpha(30),
                      labelStyle: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: !_filterByThisScreenOnly ? const Color(0xFF2CAC5C) : const Color(0xFF64748B),
                      ),
                      onSelected: (selected) {
                        setState(() => _filterByThisScreenOnly = false);
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
          
          Expanded(child: widget.child),
          
          // Persistent Floating-style Bottom Panel Shortcut
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withAlpha(5),
                  blurRadius: 10,
                  offset: const Offset(0, -3),
                )
              ],
            ),
            child: SafeArea(
              top: false,
              child: ElevatedButton.icon(
                icon: const Icon(Icons.assessment_outlined, size: 18),
                label: Text(
                  _filterByThisScreenOnly
                      ? 'View Logs for "${widget.sourceTag}"'
                      : 'View All Live System Logs',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2CAC5C),
                  foregroundColor: Colors.white,
                  minimumSize: const Size(double.infinity, 50),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                onPressed: _navigateToLogs,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _navigateToLogs() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const DatabaseViewerScreen(),
        settings: RouteSettings(
          name: '/db_viewer',
          arguments: _filterByThisScreenOnly ? widget.sourceTag : null,
        ),
      ),
    );
  }
}

void showDemoSnackbar(BuildContext context, String eventType) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Row(
        children: [
          const Icon(Icons.check_circle_rounded, color: Colors.white, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text('✅ Logged: $eventType', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
          ),
        ],
      ),
      backgroundColor: const Color(0xFF2CAC5C),
      behavior: SnackBarBehavior.floating,
      duration: const Duration(seconds: 1),
    ),
  );
}
