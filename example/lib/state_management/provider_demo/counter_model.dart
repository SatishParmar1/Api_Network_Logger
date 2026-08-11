import 'package:flutter/foundation.dart';
import 'package:api_network_logger/api_network_logger.dart';

class CounterModel extends ChangeNotifier {
  int _count = 0;
  int get count => _count;

  void increment() {
    _count++;
    ApiLogger.instance.logSystemTrace('provider', {
      'action': 'increment',
      'nextState': _count.toString(),
      'timestamp': DateTime.now().toIso8601String(),
    });
    notifyListeners();
  }

  void decrement() {
    _count--;
    ApiLogger.instance.logSystemTrace('provider', {
      'action': 'decrement',
      'nextState': _count.toString(),
      'timestamp': DateTime.now().toIso8601String(),
    });
    notifyListeners();
  }

  void triggerError() {
    ApiLogger.instance.logSystemTrace('provider_error', {
      'action': 'error',
      'error': 'Simulated Provider error!',
      'timestamp': DateTime.now().toIso8601String(),
    });
    throw StateError('Simulated intentional Provider state management exception!');
  }
}
