import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:api_network_logger/api_network_logger.dart';

final counterProvider = StateNotifierProvider<CounterNotifier, int>((ref) => CounterNotifier());

class CounterNotifier extends StateNotifier<int> {
  CounterNotifier() : super(0);

  void increment() => state++;
  void decrement() => state--;
  void triggerError() {
    throw StateError('Simulated intentional Riverpod state management exception!');
  }
}

class ApiLoggerProviderObserver extends ProviderObserver {
  @override
  void didUpdateProvider(
    ProviderBase<Object?> provider,
    Object? previousValue,
    Object? newValue,
    ProviderContainer container,
  ) {
    ApiLogger.instance.logSystemTrace('riverpod', {
      'provider': provider.name ?? provider.runtimeType.toString(),
      'previousValue': previousValue.toString(),
      'newValue': newValue.toString(),
      'timestamp': DateTime.now().toIso8601String(),
    });
  }

  @override
  void providerDidFail(
    ProviderBase<Object?> provider,
    Object error,
    StackTrace stackTrace,
    ProviderContainer container,
  ) {
    ApiLogger.instance.logSystemTrace('riverpod_error', {
      'provider': provider.name ?? provider.runtimeType.toString(),
      'error': error.toString(),
      'timestamp': DateTime.now().toIso8601String(),
    });
  }
}
