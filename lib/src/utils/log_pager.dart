import 'dart:developer' as developer;

/// Loads one list of logs page by page for the console.
class LogPager<T> {
  static const int pageSize = 30;

  final Future<List<T>> Function(int limit, int offset) _fetch;
  final String Function(T) _idOf;
  final void Function() _onChanged;

  LogPager({
    required Future<List<T>> Function(int limit, int offset) fetch,
    required String Function(T) idOf,
    required void Function() onChanged,
  })  : _fetch = fetch,
        _idOf = idOf,
        _onChanged = onChanged;

  List<T> _items = [];
  bool _isLoading = true;
  bool _hasMore = false;
  bool _isLoadingMore = false;
  bool _isDisposed = false;

  /// Rows read so far, including repeats that were skipped.
  int _offset = 0;

  /// Goes up with every reload, so a slower, older one cannot overwrite a newer one.
  int _loadId = 0;

  List<T> get items => _items;

  /// Whether the first page is loading.
  bool get isLoading => _isLoading;

  /// Whether scrolling further can show more logs.
  bool get hasMore => _hasMore;

  /// Starts again from the newest log.
  Future<void> reload() async {
    if (_isDisposed) return;
    _loadId++;
    _offset = 0;
    _isLoadingMore = false;
    _isLoading = true;
    _onChanged();
    await _loadPage(const []);
  }

  Future<void> loadMore() async {
    if (_isDisposed || _isLoading || _isLoadingMore || !_hasMore) return;
    _isLoadingMore = true;
    await _loadPage(_items);
  }

  Future<void> _loadPage(List<T> previous) async {
    final loadId = _loadId;
    var page = <T>[];
    try {
      page = await _fetch(pageSize, _offset);
    } catch (e, stack) {
      developer.log('API Logger: Could not load logs.', error: e, stackTrace: stack);
    }

    // The console may have been closed, or reloaded with other filters, in the meantime
    if (_isDisposed || loadId != _loadId) return;

    // Logs added since the last page move older ones down, so some can arrive twice
    final known = previous.map(_idOf).toSet();
    _items = [...previous, ...page.where((item) => known.add(_idOf(item)))];
    _offset += page.length;
    _hasMore = page.length == pageSize;
    _isLoading = false;
    _isLoadingMore = false;
    _onChanged();
  }

  /// Stops all updates. A page that is still loading is ignored when it arrives.
  void dispose() => _isDisposed = true;
}
