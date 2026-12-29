import 'dart:async';
import 'package:api_network_logger/src/utils/log_pager.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late List<int> rows; // Newest first
  late int changes;
  late int fetches;

  LogPager<int> newPager({Future<List<int>> Function(int limit, int offset)? fetch}) {
    changes = 0;
    fetches = 0;
    return LogPager<int>(
      fetch: fetch ??
          (limit, offset) async {
            fetches++;
            return rows.skip(offset).take(limit).toList();
          },
      idOf: (row) => '$row',
      onChanged: () => changes++,
    );
  }

  setUp(() => rows = List.generate(70, (i) => 100 - i));

  test('reads 30 at a time until everything is loaded', () async {
    final pager = newPager();
    expect(pager.isLoading, isTrue);

    await pager.reload();
    expect(pager.items.length, 30);
    expect(pager.hasMore, isTrue);
    expect(pager.isLoading, isFalse);

    await pager.loadMore();
    await pager.loadMore();
    expect(pager.items, rows);
    expect(pager.hasMore, isFalse);

    await pager.loadMore();
    expect(fetches, 3);
  });

  test('logs added while scrolling cause no repeats and no gaps', () async {
    final pager = newPager();
    await pager.reload();
    final before = List.of(rows);
    rows.insertAll(0, [103, 102, 101]);
    await pager.loadMore();
    await pager.loadMore();
    await pager.loadMore();
    expect(pager.items, before);
  });

  test('asking for more several times at once loads one page', () async {
    final pager = newPager();
    await pager.reload();
    await Future.wait([pager.loadMore(), pager.loadMore(), pager.loadMore()]);
    expect(pager.items.length, 60);
  });

  test('a page that arrives after the console closed is ignored', () async {
    final result = Completer<List<int>>();
    final pager = newPager(fetch: (_, __) => result.future);
    final loading = pager.reload();
    pager.dispose();
    final changesAtClose = changes;
    result.complete([1, 2]);
    await loading;
    expect(changes, changesAtClose);
    expect(pager.items, isEmpty);
  });

  test('a slow older search cannot replace a newer one', () async {
    final results = [Completer<List<int>>(), Completer<List<int>>()];
    var call = 0;
    final pager = newPager(fetch: (_, __) => results[call++].future);
    final slow = pager.reload();
    final fast = pager.reload();
    results[1].complete([2]);
    await fast;
    results[0].complete([1]);
    await slow;
    expect(pager.items, [2]);
  });

  test('a storage error ends loading instead of hanging', () async {
    final pager = newPager(fetch: (_, __) async => throw StateError('closed'));
    await pager.reload();
    expect(pager.isLoading, isFalse);
    expect(pager.hasMore, isFalse);
  });
}
