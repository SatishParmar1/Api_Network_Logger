import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:api_network_logger/api_network_logger.dart';

// ==========================================
// 🚀 STATE MANAGEMENT (PROVIDER)
// ==========================================

class DeveloperLogsProvider extends ChangeNotifier {
  List<ApiLogEntry> _apiLogs = [];
  List<NavigationLog> _navLogs = [];
  List<SystemTraceLog> _systemTraces = [];
  List<HeatmapEvent> _heatmapEvents = [];
  bool _isLoadingApis = false;
  bool _isLoadingNavs = false;
  bool _isLoadingSystem = false;
  bool _isLoadingHeatmap = false;
  bool _hasMoreApis = true;
  bool _hasMoreNavs = true;
  bool _hasMoreSystem = true;
  int _apiOffset = 0;
  int _navOffset = 0;
  int _systemOffset = 0;
  final int _limit = 20;

  // Heatmap Filtering States
  String _selectedHeatmapRoute = 'All';
  String _heatmapTimeRange = 'All'; // 'All', '1 Hour', '24 Hours', '7 Days'
  String _heatmapSearchQuery = '';

  // Telemetry stats
  int _totalCalls = 0;
  double _successRate = 0.0;
  double _avgDuration = 0.0;
  int _errorCount = 0;

  int _currentTabIndex = 0;

  // --- Search & Filter States ---
  String _searchQuery = '';
  String _selectedTimeRange = 'All'; // 'All', '1 Hour', '24 Hours', '7 Days'
  String _selectedMethod = 'All'; // 'All', 'GET', 'POST', 'PUT', 'DELETE'
  String _selectedStatusCodeRange = 'All'; // 'All', '2xx (Success)', '3xx (Redirect)', '4xx (Client)', '5xx (Server)', '401', '403', '500'
  String _selectedLatency = 'All'; // 'All', '> 100 ms', '> 500 ms', '> 1.0s', '> 2.0s'
  bool _selectedHasErrorOnly = false;
  String _selectedSortOrder = 'Newest First'; // 'Newest First', 'Oldest First'
  
  Timer? _searchDebounce;

  List<ApiLogEntry> get apiLogs => _apiLogs;
  List<NavigationLog> get navLogs => _navLogs;
  List<SystemTraceLog> get systemTraces => _systemTraces;
  List<HeatmapEvent> get heatmapEvents => _heatmapEvents;
  bool get isLoadingApis => _isLoadingApis;
  bool get isLoadingNavs => _isLoadingNavs;
  bool get isLoadingSystem => _isLoadingSystem;
  bool get isLoadingHeatmap => _isLoadingHeatmap;
  bool get hasMoreApis => _hasMoreApis;
  bool get hasMoreNavs => _hasMoreNavs;
  bool get hasMoreSystem => _hasMoreSystem;

  // Heatmap Getters
  String get selectedHeatmapRoute => _selectedHeatmapRoute;
  String get heatmapTimeRange => _heatmapTimeRange;
  String get heatmapSearchQuery => _heatmapSearchQuery;

  List<HeatmapEvent> get filteredHeatmapEvents {
    var list = List<HeatmapEvent>.from(_heatmapEvents);
    if (_selectedHeatmapRoute != 'All') {
      list = list.where((e) => e.route == _selectedHeatmapRoute).toList();
    }
    if (_heatmapTimeRange != 'All') {
      final cutoff = _calculateHeatmapCutoff();
      if (cutoff != null) {
        list = list.where((e) => e.timestamp.isAfter(cutoff)).toList();
      }
    }
    return list;
  }

  List<String> get uniqueHeatmapRoutes {
    final routes = _heatmapEvents.map((e) => e.route).toSet().toList();
    routes.sort();
    return routes;
  }

  List<String> get filteredUniqueHeatmapRoutes {
    final list = uniqueHeatmapRoutes;
    if (_heatmapSearchQuery.trim().isEmpty) return list;
    return list.where((r) => r.toLowerCase().contains(_heatmapSearchQuery.toLowerCase().trim())).toList();
  }

  void setSelectedHeatmapRoute(String val) {
    _selectedHeatmapRoute = val;
    notifyListeners();
  }

  void setHeatmapTimeRange(String val) {
    _heatmapTimeRange = val;
    notifyListeners();
  }

  void setHeatmapSearchQuery(String val) {
    _heatmapSearchQuery = val;
    notifyListeners();
  }

  Future<void> deleteHeatmapsFiltered() async {
    final cutoff = _calculateHeatmapCutoff();
    await ApiLogger.instance.clearHeatmapEvents(
      before: cutoff,
      route: _selectedHeatmapRoute == 'All' ? null : _selectedHeatmapRoute,
    );
    // Reload state after deletion
    _heatmapEvents = await ApiLogger.instance.getHeatmapEvents();
    notifyListeners();
  }

  DateTime? _calculateHeatmapCutoff() {
    switch (_heatmapTimeRange) {
      case '1 Hour':
        return DateTime.now().subtract(const Duration(hours: 1));
      case '24 Hours':
        return DateTime.now().subtract(const Duration(hours: 24));
      case '7 Days':
        return DateTime.now().subtract(const Duration(days: 7));
      default:
        return null;
    }
  }

  int get totalCalls => _totalCalls;
  double get successRate => _successRate;
  double get avgDuration => _avgDuration;
  int get errorCount => _errorCount;
  int get currentTabIndex => _currentTabIndex;

  // Filter Value Display Getters
  String get searchQuery => _searchQuery;
  String get selectedTimeRange => _selectedTimeRange;
  String get selectedMethod => _selectedMethod;
  String get selectedStatusCodeRange => _selectedStatusCodeRange;
  String get selectedLatency => _selectedLatency;
  bool get selectedHasErrorOnly => _selectedHasErrorOnly;
  String get selectedSortOrder => _selectedSortOrder;

  // Setters for search & custom filters
  void setSelectedTimeRange(String val) { _selectedTimeRange = val; notifyListeners(); }
  void setSelectedMethod(String val) { _selectedMethod = val; notifyListeners(); }
  void setSelectedStatusCodeRange(String val) { _selectedStatusCodeRange = val; notifyListeners(); }
  void setSelectedLatency(String val) { _selectedLatency = val; notifyListeners(); }
  void setSelectedHasErrorOnly(bool val) { _selectedHasErrorOnly = val; notifyListeners(); }
  void setSelectedSortOrder(String val) { _selectedSortOrder = val; notifyListeners(); }

  void setTabIndex(int index) {
    if (_currentTabIndex != index) {
      _currentTabIndex = index;
      notifyListeners();
    }
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 300), () {
      fetchInitial();
    });
    notifyListeners();
  }

  Future<void> init() async {
    await fetchInitial();
  }

  void resetFilters() {
    _selectedTimeRange = 'All';
    _selectedMethod = 'All';
    _selectedStatusCodeRange = 'All';
    _selectedLatency = 'All';
    _selectedHasErrorOnly = false;
    _selectedSortOrder = 'Newest First';
    _searchQuery = '';
    fetchInitial();
  }

  Future<void> fetchInitial() async {
    _isLoadingApis = true;
    _isLoadingNavs = true;
    _isLoadingSystem = true;
    _isLoadingHeatmap = true;
    _apiOffset = 0;
    _navOffset = 0;
    _systemOffset = 0;
    _hasMoreApis = true;
    _hasMoreNavs = true;
    _hasMoreSystem = true;
    notifyListeners();

    try {
      final fromDate = _calculateFromDate();
      final methods = _selectedMethod == 'All' ? null : _selectedMethod;
      final statusCodes = _calculateStatusCodes();
      final minDuration = _calculateMinDuration();
      final hasError = _selectedHasErrorOnly ? true : null;

      // 1. Fetch up to 500 logs in one efficient pass to calculate telemetry statistics
      final allApisForStats = await ApiLogger.instance.getApiLogs(
        from: fromDate,
        method: methods,
        statusCodes: statusCodes,
        searchQuery: _searchQuery.trim().isEmpty ? null : _searchQuery.trim(),
        minDurationMs: minDuration,
        hasError: hasError,
        limit: 500,
      );

      _totalCalls = allApisForStats.length;
      if (_totalCalls > 0) {
        final successes = allApisForStats.where((e) => e.statusCode != null && e.statusCode! >= 200 && e.statusCode! < 300).length;
        _successRate = (successes / _totalCalls) * 100;

        final totalDuration = allApisForStats.fold<int>(0, (sum, e) => sum + e.durationMs);
        _avgDuration = totalDuration / _totalCalls;

        _errorCount = allApisForStats.where((e) => e.error != null || (e.statusCode != null && e.statusCode! >= 400)).length;
      } else {
        _successRate = 0.0;
        _avgDuration = 0.0;
        _errorCount = 0;
      }

      // 2. Fetch paginated APIs
      final apis = await ApiLogger.instance.getApiLogs(
        from: fromDate,
        method: methods,
        statusCodes: statusCodes,
        searchQuery: _searchQuery.trim().isEmpty ? null : _searchQuery.trim(),
        minDurationMs: minDuration,
        hasError: hasError,
        limit: _limit,
        offset: _apiOffset,
      );

      // Memory-sorting to support custom Oldest/Newest First filter dynamically
      if (_selectedSortOrder == 'Oldest First') {
        apis.sort((a, b) => a.timestamp.compareTo(b.timestamp));
      } else {
        apis.sort((a, b) => b.timestamp.compareTo(a.timestamp));
      }

      _apiLogs = apis;
      _apiOffset += apis.length;
      if (apis.length < _limit) {
        _hasMoreApis = false;
      }

      // 3. Fetch paginated Navs
      final navs = await ApiLogger.instance.getNavigationLogs(limit: _limit, offset: _navOffset);
      _navLogs = navs;
      _navOffset += navs.length;
      if (navs.length < _limit) {
        _hasMoreNavs = false;
      }

      // 4. Fetch paginated System Traces
      final systemLogs = await ApiLogger.instance.getSystemTraces(limit: _limit, offset: _systemOffset);
      _systemTraces = systemLogs;
      _systemOffset += systemLogs.length;
      if (systemLogs.length < _limit) {
        _hasMoreSystem = false;
      }

      // 5. Fetch Heatmap Events
      _heatmapEvents = await ApiLogger.instance.getHeatmapEvents();
    } catch (e) {
      debugPrint("Error fetching initial developer logs: $e");
    } finally {
      _isLoadingApis = false;
      _isLoadingNavs = false;
      _isLoadingSystem = false;
      _isLoadingHeatmap = false;
      notifyListeners();
    }
  }

  Future<void> loadMoreApis() async {
    if (_isLoadingApis || !_hasMoreApis) return;

    _isLoadingApis = true;
    notifyListeners();

    try {
      final fromDate = _calculateFromDate();
      final methods = _selectedMethod == 'All' ? null : _selectedMethod;
      final statusCodes = _calculateStatusCodes();
      final minDuration = _calculateMinDuration();
      final hasError = _selectedHasErrorOnly ? true : null;

      final apis = await ApiLogger.instance.getApiLogs(
        from: fromDate,
        method: methods,
        statusCodes: statusCodes,
        searchQuery: _searchQuery.trim().isEmpty ? null : _searchQuery.trim(),
        minDurationMs: minDuration,
        hasError: hasError,
        limit: _limit,
        offset: _apiOffset,
      );

      if (apis.isEmpty) {
        _hasMoreApis = false;
      } else {
        if (_selectedSortOrder == 'Oldest First') {
          apis.sort((a, b) => a.timestamp.compareTo(b.timestamp));
        } else {
          apis.sort((a, b) => b.timestamp.compareTo(a.timestamp));
        }

        _apiLogs.addAll(apis);
        _apiOffset += apis.length;
        if (apis.length < _limit) {
          _hasMoreApis = false;
        }
      }
    } catch (e) {
      debugPrint("Error loading more API logs: $e");
    } finally {
      _isLoadingApis = false;
      notifyListeners();
    }
  }

  Future<void> loadMoreNavs() async {
    if (_isLoadingNavs || !_hasMoreNavs) return;

    _isLoadingNavs = true;
    notifyListeners();

    try {
      final navs = await ApiLogger.instance.getNavigationLogs(limit: _limit, offset: _navOffset);
      if (navs.isEmpty) {
        _hasMoreNavs = false;
      } else {
        _navLogs.addAll(navs);
        _navOffset += navs.length;
        if (navs.length < _limit) {
          _hasMoreNavs = false;
        }
      }
    } catch (e) {
      debugPrint("Error loading more navigation logs: $e");
    } finally {
      _isLoadingNavs = false;
      notifyListeners();
    }
  }

  Future<void> loadMoreSystem() async {
    if (_isLoadingSystem || !_hasMoreSystem) return;

    _isLoadingSystem = true;
    notifyListeners();

    try {
      final systemLogs = await ApiLogger.instance.getSystemTraces(limit: _limit, offset: _systemOffset);
      if (systemLogs.isEmpty) {
        _hasMoreSystem = false;
      } else {
        _systemTraces.addAll(systemLogs);
        _systemOffset += systemLogs.length;
        if (systemLogs.length < _limit) {
          _hasMoreSystem = false;
        }
      }
    } catch (e) {
      debugPrint("Error loading more system logs: $e");
    } finally {
      _isLoadingSystem = false;
      notifyListeners();
    }
  }

  // --- Dynamic Mappers ---

  DateTime? _calculateFromDate() {
    switch (_selectedTimeRange) {
      case '1 Hour':
        return DateTime.now().subtract(const Duration(hours: 1));
      case '24 Hours':
        return DateTime.now().subtract(const Duration(hours: 24));
      case '7 Days':
        return DateTime.now().subtract(const Duration(days: 7));
      default:
        return null;
    }
  }

  List<int>? _calculateStatusCodes() {
    switch (_selectedStatusCodeRange) {
      case '2xx (Success)':
        return _statusCodesFrom(200);
      case '3xx (Redirect)':
        return _statusCodesFrom(300);
      case '4xx (Client)':
        return _statusCodesFrom(400);
      case '5xx (Server)':
        return _statusCodesFrom(500);
      case '401':
        return [401];
      case '403':
        return [403];
      case '500':
        return [500];
      default:
        return null;
    }
  }

  List<int> _statusCodesFrom(int first) => List.generate(100, (i) => first + i);

  int? _calculateMinDuration() {
    switch (_selectedLatency) {
      case '> 100 ms':
        return 100;
      case '> 500 ms':
        return 500;
      case '> 1.0s':
        return 1000;
      case '> 2.0s':
        return 2000;
      default:
        return null;
    }
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    super.dispose();
  }
}

// ==========================================
// 📱 SCREEN INITIALIZER (MAIN WRAPPER)
// ==========================================

class DatabaseViewerScreen extends StatelessWidget {
  const DatabaseViewerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // Check if a tag filter was passed via routes settings argument
    final String? filterTag = ModalRoute.of(context)?.settings.arguments as String?;

    return ChangeNotifierProvider(
      create: (_) {
        final provider = DeveloperLogsProvider();
        if (filterTag != null && filterTag.isNotEmpty) {
          provider.setSearchQuery(filterTag);
        }
        return provider..init();
      },
      child: const _DeveloperAppLogViewerBody(),
    );
  }
}

class _DeveloperAppLogViewerBody extends StatefulWidget {
  const _DeveloperAppLogViewerBody();

  @override
  State<_DeveloperAppLogViewerBody> createState() => _DeveloperAppLogViewerBodyState();
}

class _DeveloperAppLogViewerBodyState extends State<_DeveloperAppLogViewerBody> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging) {
        context.read<DeveloperLogsProvider>().setTabIndex(_tabController.index);
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final currentTab = context.select<DeveloperLogsProvider, int>((p) => p.currentTabIndex);

    return SafeArea(
      bottom: true,
      top: false,
      child: Scaffold(
        backgroundColor: const Color(0xFFF1F5F9),
        // Kept outside the scroll view, otherwise the search bar and filters slide underneath it
        appBar: AppBar(
          title: const Text(
            'App Logs',
            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 20, color: Color(0xFF0F172A)),
          ),
          backgroundColor: const Color(0xFFF1F5F9),
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Color(0xFF0F172A), size: 18),
            onPressed: () => Navigator.pop(context),
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh_rounded, color: Color(0xFF2CAC5C)),
              tooltip: 'Refresh Logs',
              onPressed: () => context.read<DeveloperLogsProvider>().fetchInitial(),
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: SelectionArea(
          child: NestedScrollView(
            headerSliverBuilder: (context, innerBoxIsScrolled) {
              return [
                if (currentTab == 0)
                  const SliverToBoxAdapter(
                    child: StatsHeaderView(),
                  ),
              ];
            },
            body: TabBarView(
              controller: _tabController,
              children: const [
                ApiLogsTabListView(),
                NavLogsTabListView(),
                SystemTracesTabListView(),
                UserHeatmapTabListView(),
              ],
            ),
          ),
        ),
        bottomNavigationBar: Transform(
          alignment: Alignment.center,
          transform: Matrix4.rotationX(3.14159), // Flip vertically
          child: TabBar(
            controller: _tabController,
            labelColor: const Color(0xFF2CAC5C),
            unselectedLabelColor: const Color(0xFF64748B),
            indicator: const UnderlineTabIndicator(
              borderSide: BorderSide(
                color: Color(0xFF2CAC5C),
                width: 3,
              ),
            ),
            tabs: [
              Transform(
                alignment: Alignment.center,
                transform: Matrix4.rotationX(3.14159),
                child: const Tab(
                  icon: Icon(Icons.swap_calls_rounded, size: 20),
                  text: 'API Logs',
                ),
              ),
              Transform(
                alignment: Alignment.center,
                transform: Matrix4.rotationX(3.14159),
                child: const Tab(
                  icon: Icon(Icons.timeline_rounded, size: 20),
                  text: 'Navigation',
                ),
              ),
              Transform(
                alignment: Alignment.center,
                transform: Matrix4.rotationX(3.14159),
                child: const Tab(
                  icon: Icon(Icons.analytics_rounded, size: 20),
                  text: 'System Trace',
                ),
              ),
              Transform(
                alignment: Alignment.center,
                transform: Matrix4.rotationX(3.14159),
                child: const Tab(
                  icon: Icon(Icons.map_rounded, size: 20),
                  text: 'Heatmap',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ==========================================
// 📊 TELEMETRY STATS VIEW
// ==========================================

class StatsHeaderView extends StatelessWidget {
  const StatsHeaderView({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<DeveloperLogsProvider>(
      builder: (context, provider, child) {
        return Container(
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 0),
              Row(
                children: [
                  _buildStatTile('Total Calls', '${provider.totalCalls}', Icons.bolt_rounded, const Color(0xFF2563EB)),
                  const SizedBox(width: 8),
                  _buildStatTile('Success', '${provider.successRate.toStringAsFixed(1)}%', Icons.check_circle_rounded, const Color(0xFF2CAC5C)),
                  const SizedBox(width: 8),
                  _buildStatTile('Latency', '${provider.avgDuration.toStringAsFixed(0)} ms', Icons.speed_rounded, Colors.orange),
                  const SizedBox(width: 8),
                  _buildStatTile('Failed', '${provider.errorCount}', Icons.error_outline_rounded, const Color(0xFFEF4444)),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildStatTile(String label, String value, IconData icon, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withAlpha(8),
              blurRadius: 8,
              offset: const Offset(0, 2),
            )
          ],
          border: Border.all(color: Colors.black.withAlpha(8)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 2),
            Text(
              value,
              style: const TextStyle(
                fontWeight: FontWeight.w900,
                fontSize: 14,
                color: Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: const TextStyle(
                fontSize: 8,
                fontWeight: FontWeight.w600,
                color: Color(0xFF64748B),
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 2),
          ],
        ),
      ),
    );
  }
}

// ==========================================
// 🚀 API LOGS TAB LIST (PAGINATED WITH SEARCH)
// ==========================================

class ApiLogsTabListView extends StatefulWidget {
  const ApiLogsTabListView({super.key});

  @override
  State<ApiLogsTabListView> createState() => _ApiLogsTabListViewState();
}

class _ApiLogsTabListViewState extends State<ApiLogsTabListView> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent - 200) {
      context.read<DeveloperLogsProvider>().loadMoreApis();
    }
  }

  int _calculateActiveFilterCount(DeveloperLogsProvider provider) {
    int count = 0;
    if (provider.selectedTimeRange != 'All') count++;
    if (provider.selectedMethod != 'All') count++;
    if (provider.selectedStatusCodeRange != 'All') count++;
    if (provider.selectedLatency != 'All') count++;
    if (provider.selectedHasErrorOnly) count++;
    if (provider.selectedSortOrder != 'Newest First') count++;
    return count;
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<DeveloperLogsProvider>(
      builder: (context, provider, child) {
        final logs = provider.apiLogs;
        final hasActiveFilters = _calculateActiveFilterCount(provider) > 0;

        return Column(
          children: [
            _buildSearchBar(context, provider),
            Expanded(
              child: logs.isEmpty && provider.isLoadingApis
                  ? const Center(child: CircularProgressIndicator(color: Color(0xFF2CAC5C)))
                  : logs.isEmpty
                      ? RefreshIndicator(
                          color: const Color(0xFF2CAC5C),
                          onRefresh: () => provider.fetchInitial(),
                          child: SingleChildScrollView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            child: Container(
                              height: MediaQuery.of(context).size.height * 0.45,
                              alignment: Alignment.center,
                              child: _buildEmptyState(
                                hasActiveFilters || provider.searchQuery.isNotEmpty
                                    ? 'No API logs match current filters/search.'
                                    : 'No API calls captured yet.',
                              ),
                            ),
                          ),
                        )
                      : RefreshIndicator(
                          color: const Color(0xFF2CAC5C),
                          onRefresh: () => provider.fetchInitial(),
                          child: ListView.builder(
                            controller: _scrollController,
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                            itemCount: logs.length + (provider.hasMoreApis ? 1 : 0),
                            itemBuilder: (context, index) {
                              if (index == logs.length) {
                                return const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 16),
                                  child: Center(child: CircularProgressIndicator(color: Color(0xFF2CAC5C))),
                                );
                              }

                              final entry = logs[index];
                              return ApiLogCardItem(entry: entry);
                            },
                          ),
                        ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildSearchBar(BuildContext context, DeveloperLogsProvider provider) {
    final activeFilters = _calculateActiveFilterCount(provider);
    final isFiltered = activeFilters > 0;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
      child: Row(
        children: [
          Expanded(
            child: Container(
              height: 48,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withAlpha(5),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  )
                ],
                border: Border.all(color: Colors.black.withAlpha(8)),
              ),
              child: TextField(
                onChanged: provider.setSearchQuery,
                controller: TextEditingController(text: provider.searchQuery)..selection = TextSelection.fromPosition(TextPosition(offset: provider.searchQuery.length)),
                style: const TextStyle(fontSize: 13, color: Color(0xFF0F172A), fontWeight: FontWeight.bold),
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search_rounded, color: Color(0xFF64748B), size: 20),
                  suffixIcon: provider.searchQuery.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear_rounded, color: Color(0xFF64748B), size: 16),
                          onPressed: () => provider.setSearchQuery(''),
                        )
                      : null,
                  hintText: 'Search URLs, bodies, or errors...',
                  hintStyle: const TextStyle(fontSize: 12, color: Color(0xFF64748B), fontWeight: FontWeight.normal),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          InkWell(
            onTap: () => _showFilterBottomSheet(context, provider),
            borderRadius: BorderRadius.circular(16),
            child: Container(
              height: 48,
              width: 48,
              decoration: BoxDecoration(
                color: isFiltered ? const Color(0xFF2CAC5C).withAlpha(20) : Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withAlpha(5),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  )
                ],
                border: Border.all(
                  color: isFiltered ? const Color(0xFF2CAC5C).withAlpha(50) : Colors.black.withAlpha(8),
                ),
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Icon(
                    Icons.filter_list_rounded,
                    color: isFiltered ? const Color(0xFF2CAC5C) : const Color(0xFF64748B),
                    size: 22,
                  ),
                  if (isFiltered)
                    Positioned(
                      top: 10,
                      right: 10,
                      child: Container(
                        height: 8,
                        width: 8,
                        decoration: const BoxDecoration(
                          color: Color(0xFFEF4444),
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showFilterBottomSheet(BuildContext context, DeveloperLogsProvider provider) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => LogFilterBottomSheet(provider: provider),
    );
  }

  Widget _buildEmptyState(String text) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: const Color(0xFF64748B).withAlpha(15),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.cloud_off_rounded, size: 40, color: Color(0xFF64748B)),
          ),
          const SizedBox(height: 16),
          Text(
            text,
            style: const TextStyle(
              color: Color(0xFF64748B),
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class ApiLogCardItem extends StatelessWidget {
  final ApiLogEntry entry;

  const ApiLogCardItem({super.key, required this.entry});

  @override
  Widget build(BuildContext context) {
    final isErr = entry.error != null || (entry.statusCode != null && entry.statusCode! >= 400);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(6),
            blurRadius: 10,
            offset: const Offset(0, 3),
          )
        ],
        border: Border.all(
          color: isErr ? const Color(0xFFEF4444).withAlpha(40) : Colors.black.withAlpha(10),
          width: 1,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => _showPremiumDetailBottomSheet(context, entry),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      _buildMethodBadge(entry.method),
                      const SizedBox(width: 8),
                      _buildStatusCodeBadge(entry.statusCode, entry.error),
                      const Spacer(),
                      Row(
                        children: [
                          const Icon(Icons.timer_outlined, size: 12, color: Color(0xFF64748B)),
                          const SizedBox(width: 4),
                          Text(
                            '${entry.durationMs} ms',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(width: 10),
                      const Icon(Icons.arrow_forward_ios_rounded, size: 12, color: Color(0xFF64748B)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    entry.url,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                      color: Color(0xFF0F172A),
                      fontFamily: 'monospace',
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.access_time_rounded, size: 12, color: Color(0xFF64748B)),
                          const SizedBox(width: 4),
                          Text(
                            _formatTime(entry.timestamp),
                            style: const TextStyle(fontSize: 10, color: Color(0xFF64748B)),
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          if (entry.isOffline) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFFEF4444).withAlpha(15),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: const Text(
                                'OFFLINE',
                                style: TextStyle(
                                  fontSize: 8,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFFEF4444),
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                          ],
                          if (entry.isCompressed) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFF10B981).withAlpha(15),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: const Text(
                                'ZIP',
                                style: TextStyle(
                                  fontSize: 8,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF10B981),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ==========================================
// 🚀 NAV LOGS TAB LIST (PAGINATED)
// ==========================================

class NavLogsTabListView extends StatefulWidget {
  const NavLogsTabListView({super.key});

  @override
  State<NavLogsTabListView> createState() => _NavLogsTabListViewState();
}

class _NavLogsTabListViewState extends State<NavLogsTabListView> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent - 200) {
      context.read<DeveloperLogsProvider>().loadMoreNavs();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<DeveloperLogsProvider>(
      builder: (context, provider, child) {
        final logs = provider.navLogs;

        if (logs.isEmpty && provider.isLoadingNavs) {
          return const Center(child: CircularProgressIndicator(color: Color(0xFF2CAC5C)));
        }

        if (logs.isEmpty) {
          return RefreshIndicator(
            color: const Color(0xFF2CAC5C),
            onRefresh: () => provider.fetchInitial(),
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              child: Container(
                height: MediaQuery.of(context).size.height * 0.5,
                alignment: Alignment.center,
                child: _buildEmptyState('No navigation routes logged yet.'),
              ),
            ),
          );
        }

        return RefreshIndicator(
          color: const Color(0xFF2CAC5C),
          onRefresh: () => provider.fetchInitial(),
          child: ListView.builder(
            controller: _scrollController,
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
            itemCount: logs.length + (provider.hasMoreNavs ? 1 : 0),
            itemBuilder: (context, index) {
              if (index == logs.length) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Center(child: CircularProgressIndicator(color: Color(0xFF2CAC5C))),
                );
              }

              final entry = logs[index];
              final isLast = index == logs.length - 1 && !provider.hasMoreNavs;
              return NavigationLogItem(entry: entry, index: index, isLast: isLast);
            },
          ),
        );
      },
    );
  }

  Widget _buildEmptyState(String text) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: const Color(0xFF64748B).withAlpha(15),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.cloud_off_rounded, size: 40, color: Color(0xFF64748B)),
          ),
          const SizedBox(height: 16),
          Text(
            text,
            style: const TextStyle(
              color: Color(0xFF64748B),
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class NavigationLogItem extends StatelessWidget {
  final NavigationLog entry;
  final int index;
  final bool isLast;

  const NavigationLogItem({
    super.key,
    required this.entry,
    required this.index,
    required this.isLast,
  });

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Column(
            children: [
              Container(
                width: 14,
                height: 14,
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: index == 0 ? const Color(0xFF2CAC5C) : const Color(0xFF2563EB),
                    width: 3.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: (index == 0 ? const Color(0xFF2CAC5C) : const Color(0xFF2563EB)).withAlpha(80),
                      blurRadius: 6,
                      spreadRadius: 1,
                    )
                  ],
                ),
              ),
              if (!isLast)
                Expanded(
                  child: Container(
                    width: 2,
                    color: Colors.grey.shade300,
                  ),
                ),
            ],
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withAlpha(5),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    )
                  ],
                  border: Border.all(color: Colors.black.withAlpha(8)),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () => _showNavigationDetailBottomSheet(context, entry),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    'To: ${entry.toRoute}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 13,
                                      color: Color(0xFF0F172A),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  _formatTime(entry.timestamp),
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                const Icon(Icons.logout_rounded, size: 11, color: Color(0xFF64748B)),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    'From: ${entry.fromRoute ?? "Initial Application Launch"}',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: Color(0xFF64748B),
                                      fontWeight: FontWeight.w500,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                const Icon(Icons.arrow_forward_ios_rounded, size: 10, color: Color(0xFF64748B)),
                              ],
                            ),
                          ],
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
}

// ==========================================
// 🚀 SYSTEM TRACES TAB LIST (PAGINATED)
// ==========================================

class SystemTracesTabListView extends StatefulWidget {
  const SystemTracesTabListView({super.key});

  @override
  State<SystemTracesTabListView> createState() => _SystemTracesTabListViewState();
}

class _SystemTracesTabListViewState extends State<SystemTracesTabListView> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent - 200) {
      context.read<DeveloperLogsProvider>().loadMoreSystem();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<DeveloperLogsProvider>(
      builder: (context, provider, child) {
        final logs = provider.systemTraces;

        if (logs.isEmpty && provider.isLoadingSystem) {
          return const Center(child: CircularProgressIndicator(color: Color(0xFF2CAC5C)));
        }

        if (logs.isEmpty) {
          return RefreshIndicator(
            color: const Color(0xFF2CAC5C),
            onRefresh: () => provider.fetchInitial(),
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              child: Container(
                height: MediaQuery.of(context).size.height * 0.5,
                alignment: Alignment.center,
                child: _buildEmptyState('No system traces logged yet.'),
              ),
            ),
          );
        }

        return RefreshIndicator(
          color: const Color(0xFF2CAC5C),
          onRefresh: () => provider.fetchInitial(),
          child: ListView.builder(
            controller: _scrollController,
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
            itemCount: logs.length + (provider.hasMoreSystem ? 1 : 0),
            itemBuilder: (context, index) {
              if (index == logs.length) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Center(child: CircularProgressIndicator(color: Color(0xFF2CAC5C))),
                );
              }

              final entry = logs[index];
              return SystemTraceLogCardItem(entry: entry);
            },
          ),
        );
      },
    );
  }

  Widget _buildEmptyState(String text) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: const Color(0xFF64748B).withAlpha(15),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.cloud_off_rounded, size: 40, color: Color(0xFF64748B)),
          ),
          const SizedBox(height: 16),
          Text(
            text,
            style: const TextStyle(
              color: Color(0xFF64748B),
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class SystemTraceLogCardItem extends StatelessWidget {
  final SystemTraceLog entry;

  const SystemTraceLogCardItem({super.key, required this.entry});

  @override
  Widget build(BuildContext context) {
    final isCrash = entry.eventType == 'error_crash';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(6),
            blurRadius: 10,
            offset: const Offset(0, 3),
          )
        ],
        border: Border.all(
          color: isCrash ? const Color(0xFFEF4444).withAlpha(40) : Colors.black.withAlpha(10),
          width: 1,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => _showSystemTraceDetailBottomSheet(context, entry),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: isCrash ? const Color(0xFFFEE2E2) : const Color(0xFFE0F2FE),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              entry.eventType.toUpperCase(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: isCrash ? const Color(0xFFB91C1C) : const Color(0xFF0369A1),
                                fontWeight: FontWeight.w900,
                                fontSize: 9,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Row(
                        children: [
                          const Icon(Icons.access_time_rounded, size: 12, color: Color(0xFF64748B)),
                          const SizedBox(width: 4),
                          Text(
                            _formatTime(entry.timestamp),
                            style: const TextStyle(fontSize: 10, color: Color(0xFF64748B)),
                          ),
                        ],
                      ),
                      const SizedBox(width: 10),
                      const Icon(Icons.arrow_forward_ios_rounded, size: 12, color: Color(0xFF64748B)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Recorded Timestamp: ${entry.timestamp.toIso8601String()}',
                    style: const TextStyle(fontSize: 11, color: Color(0xFF64748B), fontFamily: 'monospace'),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    isCrash 
                        ? 'Snap on system crash or error caught.' 
                        : 'Static startup system and package metadata trace.',
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

void _showSystemTraceDetailBottomSheet(BuildContext context, SystemTraceLog entry) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) {
      return DraggableScrollableSheet(
        initialChildSize: 0.8,
        minChildSize: 0.6,
        maxChildSize: 0.95,
        builder: (context, scrollController) {
          return SelectionArea(
            child: Container(
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              ),
              child: Column(
                children: [
                  const SizedBox(height: 12),
                  Container(
                    width: 48,
                    height: 5,
                    decoration: BoxDecoration(
                      color: Colors.grey.withAlpha(50),
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  const SizedBox(height: 16),

                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: const Color(0xFF10B981).withAlpha(15),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(Icons.analytics_rounded, color: Color(0xFF10B981), size: 20),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'System Trace Detail (${entry.eventType.toUpperCase()})',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: Color(0xFF0F172A)),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded, color: Color(0xFF64748B)),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ],
                    ),
                  ),

                  Expanded(
                    child: ListView(
                      controller: scrollController,
                      padding: const EdgeInsets.all(20),
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Expanded(
                              child: Text(
                                'TELEMETRY DATA (JSON)',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Color(0xFF64748B), letterSpacing: 1.1),
                              ),
                            ),
                            InkWell(
                              onTap: () {
                                Clipboard.setData(ClipboardData(text: _formatJson(jsonEncode(entry.data))));
                                _showPremiumToast(context, 'Telemetry copied!', Icons.copy_all_rounded);
                              },
                              child: const Row(
                                children: [
                                  Icon(Icons.copy_all_rounded, size: 12, color: Color(0xFF2CAC5C)),
                                  SizedBox(width: 4),
                                  Text('Copy Telemetry', style: TextStyle(fontSize: 11, color: Color(0xFF2CAC5C), fontWeight: FontWeight.bold)),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0F172A),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: SelectableText(
                            _formatJson(jsonEncode(entry.data)),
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
                ],
              ),
            ),
          );
        },
      );
    },
  );
}

// ==========================================
// 🚀 USER HEATMAP TAB LIST VIEW (PAGINATED)
// ==========================================

class UserHeatmapTabListView extends StatefulWidget {
  const UserHeatmapTabListView({super.key});

  @override
  State<UserHeatmapTabListView> createState() => _UserHeatmapTabListViewState();
}

class _UserHeatmapTabListViewState extends State<UserHeatmapTabListView> {
  @override
  Widget build(BuildContext context) {
    return Consumer<DeveloperLogsProvider>(
      builder: (context, provider, child) {
        final events = provider.heatmapEvents;
        final filteredEvents = provider.filteredHeatmapEvents;

        if (events.isEmpty && provider.isLoadingHeatmap) {
          return const Center(child: CircularProgressIndicator(color: Color(0xFF2CAC5C)));
        }

        if (events.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: const Color(0xFF64748B).withAlpha(15),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.map_rounded, size: 40, color: Color(0xFF64748B)),
                ),
                const SizedBox(height: 16),
                const Text(
                  'No heatmap events captured yet.',
                  style: TextStyle(color: Color(0xFF64748B), fontSize: 14, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Wrap widgets in HeatmapListener to capture taps!',
                  style: TextStyle(color: Color(0xFF64748B), fontSize: 11),
                ),
              ],
            ),
          );
        }

        const double simWidth = 260;
        const double simHeight = 520;

        return Scaffold(
          backgroundColor: Colors.transparent,
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withAlpha(5),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      )
                    ],
                    border: Border.all(color: Colors.black.withAlpha(8)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          height: 38,
                          decoration: BoxDecoration(
                            color: const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: provider.heatmapTimeRange,
                              isExpanded: true,
                              icon: const Icon(Icons.arrow_drop_down, color: Color(0xFF64748B), size: 18),
                              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                              items: ['All', '1 Hour', '24 Hours', '7 Days'].map((val) {
                                return DropdownMenuItem<String>(
                                  value: val,
                                  child: Text('Time: $val', overflow: TextOverflow.ellipsis),
                                );
                              }).toList(),
                              onChanged: (val) {
                                if (val != null) provider.setHeatmapTimeRange(val);
                              },
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),

                      Expanded(
                        child: InkWell(
                          onTap: () => _showRoutePickerBottomSheet(context, provider),
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            height: 38,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            decoration: BoxDecoration(
                              color: const Color(0xFFE0F2FE),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: const Color(0xFF38BDF8).withAlpha(100)),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.map_rounded, size: 14, color: Color(0xFF0369A1)),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    provider.selectedHeatmapRoute == 'All' ? 'All Routes' : provider.selectedHeatmapRoute,
                                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF0369A1)),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const Icon(Icons.keyboard_arrow_down_rounded, size: 14, color: Color(0xFF0369A1)),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),

                      IconButton(
                        icon: const Icon(Icons.delete_sweep_rounded, color: Color(0xFFEF4444)),
                        tooltip: 'Clear Filtered Taps',
                        onPressed: () => _showClearConfirmationDialog(context, provider),
                      ),
                    ],
                  ),
                ),
              ),

              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                  child: Center(
                    child: Column(
                      children: [
                        const Text(
                          'SIMULATED VISUAL TAP HEATMAP',
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF64748B), letterSpacing: 1.1),
                        ),
                        const SizedBox(height: 12),
                        
                        Container(
                          width: simWidth,
                          height: simHeight,
                          decoration: BoxDecoration(
                            color: const Color(0xFF0F172A),
                            borderRadius: BorderRadius.circular(36),
                            border: Border.all(color: Colors.grey.shade300, width: 8),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withAlpha(20),
                                blurRadius: 16,
                                spreadRadius: 4,
                              )
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(28),
                            child: Stack(
                              children: [
                                Positioned.fill(
                                  child: GridPaper(
                                    color: Colors.white.withAlpha(15),
                                    interval: 40,
                                    divisions: 2,
                                    subdivisions: 1,
                                  ),
                                ),
                                
                                Align(
                                  alignment: Alignment.topCenter,
                                  child: Container(
                                    margin: const EdgeInsets.only(top: 8),
                                    width: 80,
                                    height: 16,
                                    decoration: BoxDecoration(
                                      color: Colors.grey.shade800,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                  ),
                                ),

                                ...filteredEvents.map((event) {
                                  final double widthRatio = simWidth / (event.screenWidth > 0 ? event.screenWidth : 360);
                                  final double heightRatio = simHeight / (event.screenHeight > 0 ? event.screenHeight : 720);
                                  final double mappedX = event.x * widthRatio;
                                  final double mappedY = event.y * heightRatio;

                                  return Positioned(
                                    left: mappedX - 16,
                                    top: mappedY - 16,
                                    child: Tooltip(
                                      message: 'Route: ${event.route}',
                                      child: InkWell(
                                        onTap: () => _showHeatmapPointDetailBottomSheet(context, event),
                                        borderRadius: BorderRadius.circular(20),
                                        child: Container(
                                          width: 32,
                                          height: 32,
                                          decoration: BoxDecoration(
                                            color: const Color(0xFF10B981).withAlpha(100),
                                            shape: BoxShape.circle,
                                            border: Border.all(color: const Color(0xFF2CAC5C).withAlpha(180), width: 1.5),
                                          ),
                                          child: Center(
                                            child: Container(
                                              width: 8,
                                              height: 8,
                                              decoration: const BoxDecoration(
                                                color: Color(0xFF2CAC5C),
                                                shape: BoxShape.circle,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                                }),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Displaying ${filteredEvents.length} of ${events.length} tap events.',
                          style: const TextStyle(fontSize: 11, color: Color(0xFF64748B), fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton(
            mini: true,
            backgroundColor: const Color(0xFF2CAC5C),
            onPressed: () => _showAllHeatmapsBottomSheet(context, filteredEvents),
            child: const Icon(Icons.list_alt_rounded, color: Colors.white),
          ),
        );
      },
    );
  }
}

void _showClearConfirmationDialog(BuildContext context, DeveloperLogsProvider provider) {
  showDialog(
    context: context,
    builder: (context) {
      return AlertDialog(
        title: const Text('Clear Filtered Heatmaps?', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        content: Text(
          'This will permanently delete heatmap logs matching:\n\n'
          '• Route: ${provider.selectedHeatmapRoute == 'All' ? 'All Routes' : provider.selectedHeatmapRoute}\n'
          '• Timeframe: ${provider.heatmapTimeRange == 'All' ? 'All Time' : 'Older than ${provider.heatmapTimeRange}'}',
          style: const TextStyle(fontSize: 13, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel', style: TextStyle(color: Color(0xFF64748B))),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFEF4444)),
            onPressed: () async {
              await provider.deleteHeatmapsFiltered();
              if (context.mounted) {
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Filtered heatmap events cleared successfully!'), backgroundColor: Color(0xFFEF4444)),
                );
              }
            },
            child: const Text('Clear', style: TextStyle(color: Colors.white)),
          ),
        ],
      );
    },
  );
}

void _showRoutePickerBottomSheet(BuildContext context, DeveloperLogsProvider provider) {
  provider.setHeatmapSearchQuery(''); // Reset search
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) {
      return DraggableScrollableSheet(
        initialChildSize: 0.75,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        builder: (context, scrollController) {
          return AnimatedBuilder(
            animation: provider,
            builder: (context, _) {
              final filteredRoutes = provider.filteredUniqueHeatmapRoutes;

              return Container(
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
                ),
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    Container(
                      width: 48,
                      height: 5,
                      decoration: BoxDecoration(
                        color: Colors.grey.withAlpha(50),
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    const SizedBox(height: 16),

                    Row(
                      children: [
                        const Icon(Icons.map_rounded, color: Color(0xFF0369A1), size: 22),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Text(
                            'Select Screen Route',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: Color(0xFF0F172A)),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded, color: Color(0xFF64748B)),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ],
                    ),
                    const Divider(),
                    const SizedBox(height: 10),

                    Container(
                      height: 44,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.black.withAlpha(5)),
                      ),
                      child: TextField(
                        onChanged: provider.setHeatmapSearchQuery,
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                        decoration: InputDecoration(
                          prefixIcon: const Icon(Icons.search_rounded, color: Color(0xFF64748B), size: 18),
                          suffixIcon: provider.heatmapSearchQuery.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear_rounded, color: Color(0xFF64748B), size: 14),
                                  onPressed: () => provider.setHeatmapSearchQuery(''),
                                )
                              : null,
                          hintText: 'Search route names...',
                          hintStyle: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B), fontWeight: FontWeight.normal),
                          border: InputBorder.none,
                          contentPadding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    Expanded(
                      child: ListView(
                        controller: scrollController,
                        children: [
                          ListTile(
                            leading: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: const BoxDecoration(color: Color(0xFFF1F5F9), shape: BoxShape.circle),
                              child: const Icon(Icons.all_inclusive, size: 16, color: Color(0xFF0F172A)),
                            ),
                            title: const Text('Show All Routes Combined', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                            selected: provider.selectedHeatmapRoute == 'All',
                            selectedTileColor: const Color(0xFF2CAC5C).withAlpha(15),
                            selectedColor: const Color(0xFF2CAC5C),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            onTap: () {
                              provider.setSelectedHeatmapRoute('All');
                              Navigator.pop(context);
                            },
                          ),
                          const Divider(height: 20),

                          if (filteredRoutes.isEmpty)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 40),
                              child: Center(
                                child: Text('No matching screen routes.', style: TextStyle(color: Color(0xFF64748B), fontSize: 12.5)),
                              ),
                            )
                          else
                            ...filteredRoutes.map((route) {
                              final isSelected = provider.selectedHeatmapRoute == route;

                              return Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: ListTile(
                                  leading: Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: isSelected ? const Color(0xFFD1FAE5) : const Color(0xFFF1F5F9),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(Icons.ads_click_rounded, size: 16, color: isSelected ? const Color(0xFF2CAC5C) : const Color(0xFF0369A1)),
                                  ),
                                  title: Text(route, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5)),
                                  selected: isSelected,
                                  selectedTileColor: const Color(0xFF2CAC5C).withAlpha(15),
                                  selectedColor: const Color(0xFF2CAC5C),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                  onTap: () {
                                    provider.setSelectedHeatmapRoute(route);
                                    Navigator.pop(context);
                                  },
                                ),
                              );
                            }),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      );
    },
  );
}

void _showHeatmapPointDetailBottomSheet(BuildContext context, HeatmapEvent event) {
  showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (context) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.ads_click_rounded, color: Color(0xFF2CAC5C), size: 24),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'Tap Coordinate Trace',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: Color(0xFF0F172A)),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, color: Color(0xFF64748B)),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const Divider(),
              const SizedBox(height: 10),
              _buildHeatmapDetailRow('Screen Location', 'X: ${event.x.toStringAsFixed(1)} • Y: ${event.y.toStringAsFixed(1)}'),
              _buildHeatmapDetailRow('Original Screen Sizing', '${event.screenWidth.toStringAsFixed(0)} x ${event.screenHeight.toStringAsFixed(0)}'),
              _buildHeatmapDetailRow('Active Route', event.route),
              _buildHeatmapDetailRow('Timestamp', event.timestamp.toIso8601String()),
              const SizedBox(height: 16),
            ],
          ),
        ),
      );
    },
  );
}

void _showAllHeatmapsBottomSheet(BuildContext context, List<HeatmapEvent> events) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) {
      return DraggableScrollableSheet(
        initialChildSize: 0.8,
        minChildSize: 0.6,
        maxChildSize: 0.95,
        builder: (context, scrollController) {
          return Container(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            ),
            child: Column(
              children: [
                Container(
                  width: 48,
                  height: 5,
                  decoration: BoxDecoration(
                    color: Colors.grey.withAlpha(50),
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                const SizedBox(height: 16),

                Row(
                  children: [
                    const Icon(Icons.list_alt_rounded, color: Color(0xFF2CAC5C), size: 24),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text(
                        'All Heatmap Logs',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: Color(0xFF0F172A)),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, color: Color(0xFF64748B)),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
                const Divider(),

                Expanded(
                  child: ListView.builder(
                    controller: scrollController,
                    itemCount: events.length,
                    itemBuilder: (context, index) {
                      final item = events[index];
                      return Card(
                        elevation: 0,
                        margin: const EdgeInsets.only(bottom: 8),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(color: Colors.grey.shade200),
                        ),
                        child: ListTile(
                          leading: const CircleAvatar(
                            backgroundColor: Color(0xFFE0F2FE),
                            child: Icon(Icons.ads_click_rounded, color: Color(0xFF0369A1), size: 18),
                          ),
                          title: Text(
                            'Point: X:${item.x.toStringAsFixed(0)} Y:${item.y.toStringAsFixed(0)}',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                          ),
                          subtitle: Text(
                            'Route: ${item.route} • Sizing: ${item.screenWidth.toStringAsFixed(0)}x${item.screenHeight.toStringAsFixed(0)}',
                            style: const TextStyle(fontSize: 11, color: Colors.black54),
                          ),
                          trailing: Text(
                            '${item.timestamp.hour}:${item.timestamp.minute.toString().padLeft(2, '0')}',
                            style: const TextStyle(fontSize: 10, color: Colors.black45),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      );
    },
  );
}

Widget _buildHeatmapDetailRow(String label, String value) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
        const SizedBox(width: 16),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF0F172A), fontFamily: 'monospace'),
          ),
        ),
      ],
    ),
  );
}

// ==========================================
// 🛠️ HELPER STYLES & METHODS (FILE SCOPE)
// ==========================================

Widget _buildMethodBadge(String method, {bool big = false}) {
  Color bg;
  Color fg;
  switch (method.toUpperCase()) {
    case 'GET':
      bg = const Color(0xFFE0F2FE);
      fg = const Color(0xFF0369A1);
      break;
    case 'POST':
      bg = const Color(0xFFF3E8FF);
      fg = const Color(0xFF6B21A8);
      break;
    case 'PUT':
      bg = const Color(0xFFE0F2FE);
      fg = const Color(0xFF1D4ED8);
      break;
    case 'DELETE':
      bg = const Color(0xFFFEE2E2);
      fg = const Color(0xFFB91C1C);
      break;
    default:
      bg = const Color(0xFFF1F5F9);
      fg = const Color(0xFF334155);
  }

  return Container(
    padding: EdgeInsets.symmetric(horizontal: big ? 12 : 8, vertical: big ? 6 : 3),
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(8),
    ),
    child: Text(
      method.toUpperCase(),
      style: TextStyle(
        color: fg,
        fontWeight: FontWeight.w900,
        fontSize: big ? 12 : 9,
        letterSpacing: 0.5,
      ),
    ),
  );
}

Widget _buildStatusCodeBadge(int? statusCode, String? error) {
  Color bg;
  Color fg;
  String text;

  if (error != null) {
    bg = const Color(0xFFFEE2E2);
    fg = const Color(0xFFEF4444);
    text = 'ERR';
  } else if (statusCode == null) {
    bg = const Color(0xFFFEF3C7);
    fg = const Color(0xFFD97706);
    text = 'PENDING';
  } else if (statusCode >= 200 && statusCode < 300) {
    bg = const Color(0xFFD1FAE5);
    fg = const Color(0xFF10B981);
    text = statusCode.toString();
  } else {
    bg = const Color(0xFFFEE2E2);
    fg = const Color(0xFFEF4444);
    text = statusCode.toString();
  }

  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(8),
    ),
    child: Text(
      text,
      style: TextStyle(
        color: fg,
        fontWeight: FontWeight.w900,
        fontSize: 9,
      ),
    ),
  );
}

String _formatTime(DateTime time) {
  return '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}:${time.second.toString().padLeft(2, '0')}';
}

String _formatJson(String? raw) {
  if (raw == null || raw.trim().isEmpty) return 'No Payload';
  try {
    final decoded = jsonDecode(raw);
    return const JsonEncoder.withIndent('  ').convert(decoded);
  } catch (_) {
    return raw;
  }
}

void _showPremiumToast(BuildContext context, String message, IconData icon) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Row(
        children: [
          Icon(icon, color: Colors.white, size: 18),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 13,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
      backgroundColor: const Color(0xFF2CAC5C),
      behavior: SnackBarBehavior.floating,
      elevation: 6,
      margin: const EdgeInsets.all(20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      duration: const Duration(seconds: 2),
    ),
  );
}

String _getStatusDescription(int? statusCode) {
  if (statusCode == null) return 'Request failed or aborted';
  switch (statusCode) {
    case 200:
      return '200 OK — Success';
    case 201:
      return '201 Created — Success';
    case 400:
      return '400 Bad Request — Error';
    case 401:
      return '401 Unauthorized — Error';
    case 403:
      return '403 Forbidden — Error';
    case 404:
      return '404 Not Found — Error';
    case 500:
      return '500 Server Error — Error';
    default:
      return '$statusCode — Custom status code';
  }
}

// ==========================================
// 📥 PREMIUM BOTTOM SHEET - API DETAILS
// ==========================================

void _showPremiumDetailBottomSheet(BuildContext context, ApiLogEntry entry) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) {
      return DefaultTabController(
        length: 3,
        child: DraggableScrollableSheet(
          initialChildSize: 0.85,
          minChildSize: 0.6,
          maxChildSize: 0.95,
          builder: (context, scrollController) {
            return SelectionArea(
              child: Container(
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
                ),
                child: Column(
                  children: [
                    const SizedBox(height: 12),
                    Container(
                      width: 48,
                      height: 5,
                      decoration: BoxDecoration(
                        color: Colors.grey.withAlpha(50),
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    const SizedBox(height: 16),

                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          _buildMethodBadge(entry.method, big: true),
                          const SizedBox(width: 8),
                          _buildStatusCodeBadge(entry.statusCode, entry.error),
                          const Spacer(),
                          IconButton(
                            icon: const Icon(Icons.close_rounded, color: Color(0xFF64748B)),
                            onPressed: () => Navigator.pop(context),
                          ),
                        ],
                      ),
                    ),

                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 10, 20, 8),
                      child: InkWell(
                        onTap: () {
                          Clipboard.setData(ClipboardData(text: entry.url));
                          _showPremiumToast(context, 'URL copied to clipboard!', Icons.link_rounded);
                        },
                        borderRadius: BorderRadius.circular(16),
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: Colors.black.withAlpha(8)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.link_rounded, size: 16, color: Color(0xFF64748B)),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  entry.url,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF0F172A),
                                    fontFamily: 'monospace',
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 8),
                              const Icon(Icons.copy_all_rounded, size: 16, color: Color(0xFF2CAC5C)),
                            ],
                          ),
                        ),
                      ),
                    ),

                    TabBar(
                      labelColor: const Color(0xFF2CAC5C),
                      unselectedLabelColor: const Color(0xFF64748B),
                      indicatorColor: const Color(0xFF2CAC5C),
                      indicatorWeight: 3,
                      indicatorSize: TabBarIndicatorSize.label,
                      labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                      unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.normal, fontSize: 13),
                      tabs: const [
                        Tab(text: 'Overview'),
                        Tab(text: 'Request'),
                        Tab(text: 'Response'),
                      ],
                    ),

                    Expanded(
                      child: TabBarView(
                        children: [
                          _buildBottomSheetOverview(entry, scrollController),
                          _buildBottomSheetRequest(entry, scrollController, context),
                          _buildBottomSheetResponse(entry, scrollController, context),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      );
    },
  );
}

Widget _buildBottomSheetOverview(ApiLogEntry entry, ScrollController scrollController) {
  return ListView(
    controller: scrollController,
    padding: const EdgeInsets.all(20),
    children: [
      Row(
        children: [
          _buildOverviewGridTile('Latency', '${entry.durationMs} ms', Icons.speed_rounded, Colors.orange),
          const SizedBox(width: 10),
          _buildOverviewGridTile('Type', 'REST / JSON', Icons.api_rounded, const Color(0xFF2563EB)),
        ],
      ),
      const SizedBox(height: 10),
      Row(
        children: [
          _buildOverviewGridTile('Offline event', entry.isOffline ? 'OFFLINE' : 'ONLINE', Icons.cloud_off_rounded, Colors.teal),
          const SizedBox(width: 10),
          _buildOverviewGridTile('Compressed', entry.isCompressed ? 'COMPRESSED' : 'RAW', Icons.compress_rounded, Colors.purple),
        ],
      ),
      const SizedBox(height: 20),
      const Text(
        'METADATA DETAILS',
        style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Color(0xFF64748B), letterSpacing: 1.1),
      ),
      const SizedBox(height: 8),
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.black.withAlpha(8)),
        ),
        child: Column(
          children: [
            _buildMetadataValueRow('Logged at', entry.timestamp.toIso8601String()),
            const Divider(height: 16),
            _buildMetadataValueRow('Transaction UUID', entry.id),
            const Divider(height: 16),
            _buildMetadataValueRow('HTTP Protocol', 'HTTP/1.1'),
            const Divider(height: 16),
            _buildMetadataValueRow('Status Description', _getStatusDescription(entry.statusCode)),
          ],
        ),
      ),
      if (entry.deviceContext != null && entry.deviceContext!.isNotEmpty) ...[
        const SizedBox(height: 20),
        const Text(
          'DEVICE CONTEXT',
          style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Color(0xFF64748B), letterSpacing: 1.1),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.black.withAlpha(8)),
          ),
          child: Column(
            children: entry.deviceContext!.entries.map((item) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 8.0),
                child: _buildMetadataValueRow(item.key, item.value.toString()),
              );
            }).toList(),
          ),
        ),
      ],
      if (entry.error != null) ...[
        const SizedBox(height: 20),
        const Text(
          'ERROR STACK TRACE',
          style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Color(0xFFEF4444), letterSpacing: 1.1),
        ),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFFFEE2E2),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFEF4444).withAlpha(40)),
          ),
          child: Text(
            entry.error!,
            style: const TextStyle(
              fontFamily: 'monospace',
              fontSize: 11,
              color: Color(0xFFB91C1C),
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    ],
  );
}

Widget _buildBottomSheetRequest(ApiLogEntry entry, ScrollController scrollController, BuildContext context) {
  return ListView(
    controller: scrollController,
    padding: const EdgeInsets.all(20),
    children: [
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Expanded(
            child: Text(
              'REQUEST HEADERS',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Color(0xFF64748B), letterSpacing: 1.1),
            ),
          ),
          InkWell(
            onTap: () {
              Clipboard.setData(ClipboardData(text: jsonEncode(entry.requestHeaders)));
              _showPremiumToast(context, 'Request headers copied!', Icons.copy_rounded);
            },
            child: const Row(
              children: [
                Icon(Icons.copy_rounded, size: 12, color: Color(0xFF2CAC5C)),
                SizedBox(width: 4),
                Text('Copy All', style: TextStyle(fontSize: 11, color: Color(0xFF2CAC5C), fontWeight: FontWeight.bold)),
              ],
            ),
          ),
        ],
      ),
      const SizedBox(height: 8),
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.black.withAlpha(8)),
        ),
        child: entry.requestHeaders.isEmpty
            ? const Center(child: Text('No request headers', style: TextStyle(fontSize: 12, color: Colors.grey)))
            : Column(
                children: entry.requestHeaders.entries.map((header) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8.0),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 3,
                          child: Text(
                            header.key,
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Color(0xFF0F172A), fontFamily: 'monospace'),
                          ),
                        ),
                        const Text(': ', style: TextStyle(fontSize: 11)),
                        Expanded(
                          flex: 7,
                          child: Text(
                            header.value,
                            style: const TextStyle(fontSize: 11, color: Color(0xFF64748B), fontFamily: 'monospace'),
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
      ),
      const SizedBox(height: 20),
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Expanded(
            child: Text(
              'REQUEST BODY',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Color(0xFF64748B), letterSpacing: 1.1),
            ),
          ),
          if (entry.requestBody != null)
            InkWell(
              onTap: () {
                Clipboard.setData(ClipboardData(text: _formatJson(entry.requestBody)));
                _showPremiumToast(context, 'Request body copied!', Icons.copy_all_rounded);
              },
              child: const Row(
                children: [
                  Icon(Icons.copy_all_rounded, size: 12, color: Color(0xFF2CAC5C)),
                  SizedBox(width: 4),
                  Text('Copy Body', style: TextStyle(fontSize: 11, color: Color(0xFF2CAC5C), fontWeight: FontWeight.bold)),
                ],
              ),
            ),
        ],
      ),
      const SizedBox(height: 8),
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFF0F172A),
          borderRadius: BorderRadius.circular(16),
        ),
        child: SelectableText(
          _formatJson(entry.requestBody),
          style: const TextStyle(
            fontFamily: 'monospace',
            fontSize: 11,
            color: Color(0xFF10B981),
          ),
        ),
      ),
    ],
  );
}

Widget _buildBottomSheetResponse(ApiLogEntry entry, ScrollController scrollController, BuildContext context) {
  return ListView(
    controller: scrollController,
    padding: const EdgeInsets.all(20),
    children: [
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Expanded(
            child: Text(
              'RESPONSE HEADERS',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Color(0xFF64748B), letterSpacing: 1.1),
            ),
          ),
          if (entry.responseHeaders != null)
            InkWell(
              onTap: () {
                Clipboard.setData(ClipboardData(text: jsonEncode(entry.responseHeaders)));
                _showPremiumToast(context, 'Response headers copied!', Icons.copy_rounded);
              },
              child: const Row(
                children: [
                  Icon(Icons.copy_rounded, size: 12, color: Color(0xFF2CAC5C)),
                  SizedBox(width: 4),
                  Text('Copy All', style: TextStyle(fontSize: 11, color: Color(0xFF2CAC5C), fontWeight: FontWeight.bold)),
                ],
              ),
            ),
        ],
      ),
      const SizedBox(height: 8),
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.black.withAlpha(8)),
        ),
        child: entry.responseHeaders == null || entry.responseHeaders!.isEmpty
            ? const Center(child: Text('No response headers', style: TextStyle(fontSize: 12, color: Colors.grey)))
            : Column(
                children: entry.responseHeaders!.entries.map((header) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8.0),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 3,
                          child: Text(
                            header.key,
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Color(0xFF0F172A), fontFamily: 'monospace'),
                          ),
                        ),
                        const Text(': ', style: TextStyle(fontSize: 11)),
                        Expanded(
                          flex: 7,
                          child: Text(
                            header.value,
                            style: const TextStyle(fontSize: 11, color: Color(0xFF64748B), fontFamily: 'monospace'),
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
      ),
      const SizedBox(height: 20),
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Expanded(
            child: Text(
              'RESPONSE BODY',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Color(0xFF64748B), letterSpacing: 1.1),
            ),
          ),
          if (entry.responseBody != null)
            InkWell(
              onTap: () {
                Clipboard.setData(ClipboardData(text: _formatJson(entry.responseBody)));
                _showPremiumToast(context, 'Response body copied!', Icons.copy_all_rounded);
              },
              child: const Row(
                children: [
                  Icon(Icons.copy_all_rounded, size: 12, color: Color(0xFF2CAC5C)),
                  SizedBox(width: 4),
                  Text('Copy Body', style: TextStyle(fontSize: 11, color: Color(0xFF2CAC5C), fontWeight: FontWeight.bold)),
                ],
              ),
            ),
        ],
      ),
      const SizedBox(height: 8),
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFF0F172A),
          borderRadius: BorderRadius.circular(16),
        ),
        child: SelectableText(
          _formatJson(entry.responseBody),
          style: const TextStyle(
            fontFamily: 'monospace',
            fontSize: 11,
            color: Color(0xFF38BDF8),
          ),
        ),
      ),
    ],
  );
}

Widget _buildOverviewGridTile(String label, String value, IconData icon, Color color) {
  return Expanded(
    child: Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.black.withAlpha(8)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withAlpha(15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Color(0xFF0F172A)),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  label,
                  style: const TextStyle(fontSize: 9, color: Color(0xFF64748B), fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

Widget _buildMetadataValueRow(String key, String val) {
  return Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      Text(
        key,
        style: const TextStyle(fontSize: 11, color: Color(0xFF64748B), fontWeight: FontWeight.w600),
      ),
      const SizedBox(width: 16),
      Expanded(
        child: Text(
          val,
          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF0F172A), fontFamily: 'monospace'),
          textAlign: TextAlign.end,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    ],
  );
}

// ==========================================
// 📥 PREMIUM BOTTOM SHEET - NAVIGATION DETAILS
// ==========================================

void _showNavigationDetailBottomSheet(BuildContext context, NavigationLog entry) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) {
      return DraggableScrollableSheet(
        initialChildSize: 0.7,
        minChildSize: 0.7,
        maxChildSize: 0.85,
        builder: (context, scrollController) {
          return SelectionArea(
            child: Container(
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              ),
              child: Column(
                children: [
                  const SizedBox(height: 12),
                  Container(
                    width: 48,
                    height: 5,
                    decoration: BoxDecoration(
                      color: Colors.grey.withAlpha(50),
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  const SizedBox(height: 16),

                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: const Color(0xFF2563EB).withAlpha(15),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(Icons.timeline_rounded, color: Color(0xFF2563EB), size: 20),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Text(
                            'Navigation Detail',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: Color(0xFF0F172A)),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded, color: Color(0xFF64748B)),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ],
                    ),
                  ),

                  Expanded(
                    child: ListView(
                      controller: scrollController,
                      padding: const EdgeInsets.all(20),
                      children: [
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: Colors.black.withAlpha(8)),
                          ),
                          child: Column(
                            children: [
                              _buildRouteFlowRow('From Route', entry.fromRoute ?? 'Initial Launch', Icons.logout_rounded, const Color(0xFF64748B)),
                              const Padding(
                                padding: EdgeInsets.symmetric(vertical: 8),
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: Padding(
                                    padding: EdgeInsets.only(left: 10),
                                    child: Icon(Icons.arrow_downward_rounded, size: 16, color: Color(0xFF2CAC5C)),
                                  ),
                                ),
                              ),
                              _buildRouteFlowRow('To Route', entry.toRoute, Icons.login_rounded, const Color(0xFF2CAC5C)),
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),

                        const Text(
                          'TRACE METADATA',
                          style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Color(0xFF64748B), letterSpacing: 1.1),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: Colors.black.withAlpha(8)),
                          ),
                          child: Column(
                            children: [
                              _buildMetadataValueRow('Recorded At', entry.timestamp.toIso8601String()),
                              const Divider(height: 16),
                              _buildMetadataValueRow('Trace UUID', entry.id),
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),

                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Expanded(
                              child: Text(
                                'ROUTING ARGUMENTS',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Color(0xFF64748B), letterSpacing: 1.1),
                              ),
                            ),
                            if (entry.arguments != null && entry.arguments!.isNotEmpty)
                              InkWell(
                                onTap: () {
                                  Clipboard.setData(ClipboardData(text: _formatJson(jsonEncode(entry.arguments))));
                                  _showPremiumToast(context, 'Arguments copied!', Icons.copy_all_rounded);
                                },
                                child: const Row(
                                  children: [
                                    Icon(Icons.copy_all_rounded, size: 12, color: Color(0xFF2CAC5C)),
                                    SizedBox(width: 4),
                                    Text('Copy Arguments', style: TextStyle(fontSize: 11, color: Color(0xFF2CAC5C), fontWeight: FontWeight.bold)),
                                  ],
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0F172A),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: SelectableText(
                            entry.arguments == null || entry.arguments!.isEmpty
                                ? 'No routing arguments passed'
                                : _formatJson(jsonEncode(entry.arguments)),
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 11,
                              color: entry.arguments == null || entry.arguments!.isEmpty
                                  ? const Color(0xFF64748B)
                                  : const Color(0xFF38BDF8),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );
}

Widget _buildRouteFlowRow(String label, String route, IconData icon, Color color) {
  return Row(
    children: [
      Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: color.withAlpha(15),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(icon, color: color, size: 14),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(fontSize: 9, color: Color(0xFF64748B), fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 1),
            SelectableText(
              route,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
            ),
          ],
        ),
      ),
    ],
  );
}

// ==========================================
// 🚀 HIGH-FIDELITY INTERACTIVE FILTER SHEET
// ==========================================

class LogFilterBottomSheet extends StatefulWidget {
  final DeveloperLogsProvider provider;

  const LogFilterBottomSheet({super.key, required this.provider});

  @override
  State<LogFilterBottomSheet> createState() => _LogFilterBottomSheetState();
}

class _LogFilterBottomSheetState extends State<LogFilterBottomSheet> {
  late String _timeRange;
  late String _method;
  late String _statusCodeRange;
  late String _latency;
  late bool _hasErrorOnly;
  late String _sortOrder;

  @override
  void initState() {
    super.initState();
    _timeRange = widget.provider.selectedTimeRange;
    _method = widget.provider.selectedMethod;
    _statusCodeRange = widget.provider.selectedStatusCodeRange;
    _latency = widget.provider.selectedLatency;
    _hasErrorOnly = widget.provider.selectedHasErrorOnly;
    _sortOrder = widget.provider.selectedSortOrder;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 12),
          Container(
            width: 48,
            height: 5,
            decoration: BoxDecoration(
              color: Colors.grey.withAlpha(50),
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          const SizedBox(height: 16),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Expanded(
                  child: Text(
                    'Filter API Logs',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: Color(0xFF0F172A)),
                  ),
                ),
                TextButton(
                  onPressed: () {
                    widget.provider.resetFilters();
                    Navigator.pop(context);
                  },
                  child: const Text(
                    'Reset All',
                    style: TextStyle(color: Color(0xFFEF4444), fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                ),
              ],
            ),
          ),
          const Divider(),

          Flexible(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              children: [
                _buildSectionHeader('TIME FRAME'),
                const SizedBox(height: 8),
                _buildHorizontalOptions(
                  options: ['All', '1 Hour', '24 Hours', '7 Days'],
                  selected: _timeRange,
                  onSelected: (val) => setState(() => _timeRange = val),
                ),
                const SizedBox(height: 18),

                _buildSectionHeader('HTTP METHOD'),
                const SizedBox(height: 8),
                _buildHorizontalOptions(
                  options: ['All', 'GET', 'POST', 'PUT', 'DELETE'],
                  selected: _method,
                  onSelected: (val) => setState(() => _method = val),
                ),
                const SizedBox(height: 18),

                _buildSectionHeader('RESPONSE STATUS'),
                const SizedBox(height: 8),
                _buildGridOptions(
                  options: ['All', '2xx (Success)', '3xx (Redirect)', '4xx (Client)', '5xx (Server)', '401', '403', '500'],
                  selected: _statusCodeRange,
                  onSelected: (val) => setState(() => _statusCodeRange = val),
                ),
                const SizedBox(height: 18),

                _buildSectionHeader('LATENCY THRESHOLD'),
                const SizedBox(height: 8),
                _buildHorizontalOptions(
                  options: ['All', '> 100 ms', '> 500 ms', '> 1.0s', '> 2.0s'],
                  selected: _latency,
                  onSelected: (val) => setState(() => _latency = val),
                ),
                const SizedBox(height: 18),

                _buildSectionHeader('SORT ORDER'),
                const SizedBox(height: 8),
                _buildHorizontalOptions(
                  options: ['Newest First', 'Oldest First'],
                  selected: _sortOrder,
                  onSelected: (val) => setState(() => _sortOrder = val),
                ),
                const SizedBox(height: 18),

                Container(
                  padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.black.withAlpha(5)),
                  ),
                  child: SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Failed Calls Only',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF0F172A)),
                    ),
                    subtitle: const Text(
                      'Filter and trace error exceptions only',
                      style: TextStyle(fontSize: 10, color: Color(0xFF64748B)),
                    ),
                    activeColor: const Color(0xFF2CAC5C),
                    value: _hasErrorOnly,
                    onChanged: (val) => setState(() => _hasErrorOnly = val),
                  ),
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),

          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2CAC5C),
                foregroundColor: Colors.white,
                elevation: 0,
                minimumSize: const Size(double.infinity, 50),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              onPressed: () {
                widget.provider.setSelectedTimeRange(_timeRange);
                widget.provider.setSelectedMethod(_method);
                widget.provider.setSelectedStatusCodeRange(_statusCodeRange);
                widget.provider.setSelectedLatency(_latency);
                widget.provider.setSelectedHasErrorOnly(_hasErrorOnly);
                widget.provider.setSelectedSortOrder(_sortOrder);
                widget.provider.fetchInitial();
                Navigator.pop(context);
              },
              child: const Text('Apply Filters', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Text(
      title,
      style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w900, color: Color(0xFF64748B), letterSpacing: 1.1),
    );
  }

  Widget _buildHorizontalOptions({
    required List<String> options,
    required String selected,
    required ValueChanged<String> onSelected,
  }) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: options.map((opt) {
        final isSelected = opt == selected;
        return InkWell(
          onTap: () => onSelected(opt),
          borderRadius: BorderRadius.circular(10),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: isSelected ? const Color(0xFF2CAC5C) : const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: isSelected ? Colors.transparent : Colors.black.withAlpha(5)),
            ),
            child: Text(
              opt,
              style: TextStyle(
                fontSize: 11,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                color: isSelected ? Colors.white : const Color(0xFF0F172A),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildGridOptions({
    required List<String> options,
    required String selected,
    required ValueChanged<String> onSelected,
  }) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: options.map((opt) {
        final isSelected = opt == selected;
        return InkWell(
          onTap: () => onSelected(opt),
          borderRadius: BorderRadius.circular(10),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: isSelected ? const Color(0xFF2CAC5C) : const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: isSelected ? Colors.transparent : Colors.black.withAlpha(5)),
            ),
            child: Text(
              opt,
              style: TextStyle(
                fontSize: 11,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                color: isSelected ? Colors.white : const Color(0xFF0F172A),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}
