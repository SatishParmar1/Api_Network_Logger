import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:api_network_logger/api_network_logger.dart';
import '../../shared/simulated_error.dart';

abstract class CounterEvent {}
class IncrementEvent extends CounterEvent {}
class DecrementEvent extends CounterEvent {}
class ErrorEvent extends CounterEvent {}

class CounterBloc extends Bloc<CounterEvent, int> {
  CounterBloc() : super(0) {
    on<IncrementEvent>((event, emit) => emit(state + 1));
    on<DecrementEvent>((event, emit) => emit(state - 1));
    on<ErrorEvent>((event, emit) {
      throw SimulatedError('Simulated intentional Bloc state management exception!');
    });
  }
}

class ApiLoggerBlocObserver extends BlocObserver {
  @override
  void onTransition(Bloc bloc, Transition transition) {
    super.onTransition(bloc, transition);
    ApiLogger.instance.logSystemTrace('bloc', {
      'bloc': bloc.runtimeType.toString(),
      'event': transition.event.toString().split('.').last.replaceAll('()', ''),
      'currentState': transition.currentState.toString(),
      'nextState': transition.nextState.toString(),
      'timestamp': DateTime.now().toIso8601String(),
    });
  }

  @override
  void onError(BlocBase bloc, Object error, StackTrace stackTrace) {
    super.onError(bloc, error, stackTrace);
    ApiLogger.instance.logSystemTrace('bloc_error', {
      'bloc': bloc.runtimeType.toString(),
      'error': error.toString(),
      'timestamp': DateTime.now().toIso8601String(),
    });
  }
}
