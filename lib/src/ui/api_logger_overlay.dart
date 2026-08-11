import 'dart:convert';
import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../api_logger_base.dart';
import '../models/api_log_entry.dart';
import '../models/navigation_log.dart';

/// Floating Trigger overlay widget for debugging API calls & routes.
/// Tree-shaken out of production automatically unless [enableOverlay] is explicitly forced.
class ApiLoggerOverlay extends StatefulWidget {
  final Widget child;
  final bool? enableOverlay;

  const ApiLoggerOverlay({
    super.key,
    required this.child,
    this.enableOverlay,
  });

  @override
  State<ApiLoggerOverlay> createState() => _ApiLoggerOverlayState();
}

class _ApiLoggerOverlayState extends State<ApiLoggerOverlay> {
  Offset _bubbleOffset = const Offset(20, 100);
  bool _isDragging = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Default bubble to bottom-right corner of screen
    final size = MediaQuery.of(context).size;
    _bubbleOffset = Offset(size.width - 70, size.height - 130);
  }

  @override
  Widget build(BuildContext context) {
    final isEnabled = widget.enableOverlay ?? ApiLogger.instance.config.showOverlay;
    if (!isEnabled) {
      return widget.child;
    }

    return Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(
        children: [
          widget.child,
          Positioned(
            left: _bubbleOffset.dx,
            top: _bubbleOffset.dy,
            child: GestureDetector(
              onPanStart: (_) => setState(() => _isDragging = true),
              onPanUpdate: (details) {
                setState(() {
                  final size = MediaQuery.of(context).size;
                  _bubbleOffset += details.delta;
                  // Restrict bubble inside screen bounds
                  _bubbleOffset = Offset(
                    _bubbleOffset.dx.clamp(10, size.width - 70),
                    _bubbleOffset.dy.clamp(50, size.height - 100),
                  );
                });
              },
              onPanEnd: (_) => setState(() => _isDragging = false),
              onTap: () {
                if (!_isDragging) {
                  _showConsole(context);
                }
              },
              child: AnimatedScale(
                scale: _isDragging ? 1.15 : 1.0,
                duration: const Duration(milliseconds: 150),
                child: Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    color: const Color.fromARGB(255, 44, 172, 92).withAlpha(230), // Brand Theme Color
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withAlpha(51),
                        blurRadius: 10,
                        spreadRadius: 2,
                        offset: const Offset(0, 4),
                      ),
                    ],
                    border: Border.all(
                      color: Colors.white.withAlpha(102),
                      width: 1.5,
                    ),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(27),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
                      child: const Center(
                        child: Icon(
                          Icons.bug_report_rounded,
                          color: Colors.white,
                          size: 26,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showConsole(BuildContext context) {
    final targetContext = ApiLogger.instance.navigatorKey.currentContext ?? context;
    showModalBottomSheet(
      context: targetContext,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const FractionallySizedBox(
        heightFactor: 0.9,
        child: ApiLoggerConsoleSheet(),
      ),
    );
  }
}

/// Dynamic console viewer holding tab bars, full search filters, and detail expansions.
class ApiLoggerConsoleSheet extends StatefulWidget {
  const ApiLoggerConsoleSheet({super.key});

  @override
  State<ApiLoggerConsoleSheet> createState() => _ApiLoggerConsoleSheetState();
}

class _ApiLoggerConsoleSheetState extends State<ApiLoggerConsoleSheet> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final TextEditingController _searchController = TextEditingController();
  
  // Filtering state
  String? _selectedMethod;
  List<int>? _selectedStatusCodes;
  bool _onlyErrors = false;

  List<ApiLogEntry> _apiLogs = [];
  List<NavigationLog> _navLogs = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() => _loadLogs());
    _loadLogs();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadLogs() async {
    setState(() => _isLoading = true);
    try {
      if (_tabController.index == 0) {
        final logs = await ApiLogger.instance.getApiLogs(
          method: _selectedMethod,
          statusCodes: _selectedStatusCodes,
          searchQuery: _searchController.text,
          hasError: _onlyErrors ? true : null,
        );
        setState(() => _apiLogs = logs);
      } else {
        final logs = await ApiLogger.instance.getNavigationLogs();
        setState(() => _navLogs = logs);
      }
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withAlpha(217),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border.all(color: Colors.white.withAlpha(153), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(38),
            blurRadius: 25,
            spreadRadius: 5,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
          child: Column(
            children: [
              // Glassmorphic Header Indicator
              Center(
                child: Container(
                  margin: const EdgeInsets.symmetric(vertical: 12),
                  width: 44,
                  height: 5,
                  decoration: BoxDecoration(
                    color: Colors.black.withAlpha(51),
                    borderRadius: BorderRadius.circular(2.5),
                  ),
                ),
              ),

              // Title bar + Export/Clear buttons
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Developer Console',
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: const Color(0x0F172A00 + 0xFF000000 + 0x0F172A), // Dark slate #0F172A
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Row(
                      children: [
                        IconButton(
                          icon: const Icon(Icons.share_rounded, color: Color(0xFF2563EB)), // #2563EB Royal Blue
                          tooltip: 'Export Logs',
                          onPressed: _triggerExport,
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent),
                          tooltip: 'Clear Logs',
                          onPressed: _triggerClear,
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // Tabs
              TabBar(
                controller: _tabController,
                labelColor: const Color(0xFF2563EB),
                unselectedLabelColor: Colors.black54,
                indicatorColor: const Color(0xFF2CAC5C), // brand Theme Color
                tabs: const [
                  Tab(text: 'API Logs'),
                  Tab(text: 'Navigation'),
                ],
              ),

              const SizedBox(height: 8),

              // Search & Quick Filters (API Log tab only)
              if (_tabController.index == 0) _buildApiFilterControls(),

              // Core Data List View
              Expanded(
                child: _isLoading
                    ? const Center(child: CircularProgressIndicator(color: Color(0xFF2CAC5C)))
                    : TabBarView(
                        controller: _tabController,
                        children: [
                          _buildApiLogsList(),
                          _buildNavLogsList(),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildApiFilterControls() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: [
          // Search Field
          TextField(
            controller: _searchController,
            onSubmitted: (_) => _loadLogs(),
            style: const TextStyle(fontSize: 14),
            decoration: InputDecoration(
              hintText: 'Search URL, body, code...',
              prefixIcon: const Icon(Icons.search_rounded, size: 20),
              suffixIcon: _searchController.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear_rounded, size: 18),
                      onPressed: () {
                        _searchController.clear();
                        _loadLogs();
                      },
                    )
                  : null,
              filled: true,
              fillColor: Colors.black.withAlpha(10),
              contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 16),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 8),
          
          // Method and status filter chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildFilterChip('ALL METHODS', _selectedMethod == null, () {
                  setState(() => _selectedMethod = null);
                  _loadLogs();
                }),
                _buildFilterChip('GET', _selectedMethod == 'GET', () {
                  setState(() => _selectedMethod = 'GET');
                  _loadLogs();
                }),
                _buildFilterChip('POST', _selectedMethod == 'POST', () {
                  setState(() => _selectedMethod = 'POST');
                  _loadLogs();
                }),
                _buildFilterChip('PUT', _selectedMethod == 'PUT', () {
                  setState(() => _selectedMethod = 'PUT');
                  _loadLogs();
                }),
                _buildFilterChip('DELETE', _selectedMethod == 'DELETE', () {
                  setState(() => _selectedMethod = 'DELETE');
                  _loadLogs();
                }),
                const SizedBox(width: 8),
                Container(width: 1, height: 20, color: Colors.grey.shade400),
                const SizedBox(width: 8),
                _buildFilterChip('ALL CODES', _selectedStatusCodes == null, () {
                  setState(() => _selectedStatusCodes = null);
                  _loadLogs();
                }),
                _buildFilterChip('2xx', listEquals(_selectedStatusCodes, [200,201,202,204]), () {
                  setState(() => _selectedStatusCodes = [200, 201, 202, 204]);
                  _loadLogs();
                }),
                _buildFilterChip('4xx', listEquals(_selectedStatusCodes, [400,401,403,404,409]), () {
                  setState(() => _selectedStatusCodes = [400, 401, 403, 404, 409]);
                  _loadLogs();
                }),
                _buildFilterChip('5xx', listEquals(_selectedStatusCodes, [500,502,503,504]), () {
                  setState(() => _selectedStatusCodes = [500, 502, 503, 504]);
                  _loadLogs();
                }),
                const SizedBox(width: 8),
                Container(width: 1, height: 20, color: Colors.grey.shade400),
                const SizedBox(width: 8),
                _buildFilterChip(
                  'ERRORS ONLY',
                  _onlyErrors,
                  () {
                    setState(() => _onlyErrors = !_onlyErrors);
                    _loadLogs();
                  },
                  activeColor: Colors.redAccent,
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String text, bool active, VoidCallback onTap, {Color? activeColor}) {
    final actCol = activeColor ?? const Color(0xFF2563EB);
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ChoiceChip(
        label: Text(text, style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: active ? Colors.white : Colors.black87)),
        selected: active,
        selectedColor: actCol,
        backgroundColor: Colors.black.withAlpha(10),
        checkmarkColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0),
        onSelected: (_) => onTap(),
      ),
    );
  }

  Widget _buildApiLogsList() {
    if (_apiLogs.isEmpty) {
      return const Center(child: Text('No API Logs recorded yet.', style: TextStyle(color: Colors.black54)));
    }

    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: _apiLogs.length,
      itemBuilder: (context, idx) {
        final entry = _apiLogs[idx];
        return ApiLogListTile(entry: entry);
      },
    );
  }

  Widget _buildNavLogsList() {
    if (_navLogs.isEmpty) {
      return const Center(child: Text('No Routing Navigation events recorded.', style: TextStyle(color: Colors.black54)));
    }

    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: _navLogs.length,
      itemBuilder: (context, idx) {
        final entry = _navLogs[idx];
        return NavigationLogListTile(entry: entry);
      },
    );
  }

  void _triggerClear() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear All Logs?'),
        content: const Text('This action will permanently drop all local API logs and routing historical entries.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('CANCEL')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('CLEAR', style: TextStyle(color: Colors.redAccent)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ApiLogger.instance.clearAll();
      _loadLogs();
    }
  }

  void _triggerExport() async {
    final endpoint = ApiLogger.instance.config.exportEndpoint;
    if (endpoint == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please configure an exportEndpoint in ApiLoggerConfig to enable uploads.')),
      );
      return;
    }

    setState(() => _isLoading = true);
    try {
      final success = await ApiLogger.instance.exportLogs(
        from: DateTime.now().subtract(const Duration(days: 30)),
        to: DateTime.now(),
      );
      if (!mounted) return;
      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Logs successfully exported to remote server.')),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No logs found inside date range to export.')),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Export Failed: $e')),
      );
    } finally {
      if (mounted) {
        _loadLogs();
      }
    }
  }
}

/// Fully responsive expansion list tile for ApiLogEntries.
class ApiLogListTile extends StatefulWidget {
  final ApiLogEntry entry;
  const ApiLogListTile({super.key, required this.entry});

  @override
  State<ApiLogListTile> createState() => _ApiLogListTileState();
}

class _ApiLogListTileState extends State<ApiLogListTile> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final entry = widget.entry;
    final isSuccess = entry.statusCode != null && entry.statusCode! >= 200 && entry.statusCode! < 300;
    final isError = entry.error != null || (entry.statusCode != null && entry.statusCode! >= 400);

    Color statusColor = Colors.grey;
    if (isSuccess) statusColor = const Color(0xFF2CAC5C);
    if (isError) statusColor = Colors.redAccent;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 0,
      color: Colors.white.withAlpha(128),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.black.withAlpha(15), width: 1),
      ),
      child: Column(
        children: [
          ListTile(
            onTap: () => setState(() => _expanded = !_expanded),
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            leading: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: statusColor.withAlpha(31),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                entry.statusCode?.toString() ?? 'ERR',
                style: TextStyle(color: statusColor, fontWeight: FontWeight.bold, fontSize: 13),
              ),
            ),
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.grey.withAlpha(38),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    entry.method,
                    style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.black87),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _getShortUrl(entry.url),
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.black87),
                  ),
                ),
              ],
            ),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(
                children: [
                  Text(
                    '${entry.durationMs} ms',
                    style: TextStyle(color: Colors.grey.shade600, fontSize: 11),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    _formatTime(entry.timestamp),
                    style: TextStyle(color: Colors.grey.shade500, fontSize: 11),
                  ),
                  if (entry.isOffline) ...[
                    const SizedBox(width: 8),
                    const Icon(Icons.cloud_off_rounded, size: 12, color: Colors.orangeAccent),
                  ],
                  if (entry.isCompressed) ...[
                    const SizedBox(width: 8),
                    const Icon(Icons.compress_rounded, size: 12, color: Colors.purpleAccent),
                  ],
                ],
              ),
            ),
            trailing: Icon(
              _expanded ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded,
              color: Colors.grey,
            ),
          ),
          
          if (_expanded) ...[
            const Divider(height: 1),
            _buildExpansionDetails(entry),
          ],
        ],
      ),
    );
  }

  Widget _buildExpansionDetails(ApiLogEntry entry) {
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Full URL
          _buildDetailSection('URL', entry.url, selectable: true),

          // Error block if any
          if (entry.error != null) ...[
            const SizedBox(height: 10),
            _buildDetailSection('EXCEPTION ERROR', entry.error!, textStyle: const TextStyle(color: Colors.redAccent, fontFamily: 'monospace', fontSize: 12)),
          ],

          // Request Headers
          const SizedBox(height: 10),
          _buildJsonViewerSection('REQUEST HEADERS', entry.requestHeaders),

          // Request Body
          if (entry.requestBody != null) ...[
            const SizedBox(height: 10),
            _buildBodySection('REQUEST BODY', entry.requestBody!),
          ],

          // Response Headers
          if (entry.responseHeaders != null) ...[
            const SizedBox(height: 10),
            _buildJsonViewerSection('RESPONSE HEADERS', entry.responseHeaders!),
          ],

          // Response Body
          if (entry.responseBody != null) ...[
            const SizedBox(height: 10),
            _buildBodySection('RESPONSE BODY', entry.responseBody!),
          ],

          // Device Context
          if (entry.deviceContext != null) ...[
            const SizedBox(height: 10),
            _buildJsonViewerSection('DEVICE METADATA', entry.deviceContext!),
          ],
        ],
      ),
    );
  }

  Widget _buildDetailSection(String label, String value, {bool selectable = false, TextStyle? textStyle}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.black54)),
            GestureDetector(
              onTap: () => _copyToClipboard(value),
              child: const Icon(Icons.copy_rounded, size: 14, color: Color(0xFF2563EB)),
            ),
          ],
        ),
        const SizedBox(height: 3),
        selectable
            ? SelectableText(value, style: textStyle ?? const TextStyle(fontSize: 12))
            : Text(value, style: textStyle ?? const TextStyle(fontSize: 12)),
      ],
    );
  }

  Widget _buildBodySection(String label, String body) {
    String formatted = body;
    bool isJson = false;
    try {
      final parsed = jsonDecode(body);
      formatted = const JsonEncoder.withIndent('  ').convert(parsed);
      isJson = true;
    } catch (_) {
      // Return unformatted raw body (HTML/XML etc.)
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.black54)),
            GestureDetector(
              onTap: () => _copyToClipboard(formatted),
              child: const Icon(Icons.copy_rounded, size: 14, color: Color(0xFF2563EB)),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Colors.black.withAlpha(10),
            borderRadius: BorderRadius.circular(8),
          ),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SelectableText(
              formatted,
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 11.5,
                color: isJson ? Colors.black87 : Colors.black54,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildJsonViewerSection(String label, Map<String, dynamic> data) {
    final text = const JsonEncoder.withIndent('  ').convert(data);
    return _buildBodySection(label, text);
  }

  String _getShortUrl(String fullUrl) {
    try {
      final uri = Uri.parse(fullUrl);
      String path = uri.path;
      if (path.isEmpty) path = '/';
      return '${uri.host}$path';
    } catch (_) {
      return fullUrl;
    }
  }

  String _formatTime(DateTime time) {
    return '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}:${time.second.toString().padLeft(2, '0')}';
  }

  void _copyToClipboard(String val) {
    Clipboard.setData(ClipboardData(text: val));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Copied payload to clipboard'), duration: Duration(seconds: 1)),
    );
  }
}

/// Visual navigation/routing entry representation.
class NavigationLogListTile extends StatelessWidget {
  final NavigationLog entry;
  const NavigationLogListTile({super.key, required this.entry});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      elevation: 0,
      color: Colors.blue.withAlpha(10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.blue.withAlpha(31), width: 1),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
        leading: const Icon(Icons.navigation_rounded, color: Color(0xFF2563EB)),
        title: Row(
          children: [
            if (entry.fromRoute != null) ...[
              Text(
                entry.fromRoute!,
                style: const TextStyle(fontSize: 12, decoration: TextDecoration.lineThrough, color: Colors.black54),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 6),
                child: Icon(Icons.arrow_forward_rounded, size: 14, color: Colors.grey),
              ),
            ],
            Expanded(
              child: Text(
                entry.toRoute,
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.black87),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Time: ${_formatDateTime(entry.timestamp)}',
                style: const TextStyle(fontSize: 10, color: Colors.black45),
              ),
              if (entry.arguments != null)
                GestureDetector(
                  onTap: () => _showArgsDialog(context, entry.arguments!),
                  child: const Row(
                    children: [
                      Icon(Icons.code_rounded, size: 12, color: Color(0xFF2563EB)),
                      SizedBox(width: 2),
                      Text('ARGS', style: TextStyle(fontSize: 10, color: Color(0xFF2563EB), fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _showArgsDialog(BuildContext context, Map<String, dynamic> args) {
    final text = const JsonEncoder.withIndent('  ').convert(args);
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Route Arguments'),
        content: Scrollbar(
          child: SingleChildScrollView(
            child: SelectableText(
              text,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: text));
              Navigator.pop(context);
            },
            child: const Text('COPY'),
          ),
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('CLOSE')),
        ],
      ),
    );
  }

  String _formatDateTime(DateTime time) {
    return '${time.month}/${time.day} ${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
  }
}
