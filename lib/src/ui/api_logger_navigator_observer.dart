import 'package:flutter/widgets.dart';
import '../api_logger_base.dart';

/// A standard [NavigatorObserver] that transparently intercepts page transitions
/// and logs them into local database history.
///
/// Simply add this observer to your MaterialApp/CupertinoApp's navigatorObservers list:
/// ```dart
/// MaterialApp(
///   navigatorObservers: [ApiLoggerNavigatorObserver()],
///   ...
/// )
/// ```
class ApiLoggerNavigatorObserver extends NavigatorObserver {
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPush(route, previousRoute);
    _log(route, previousRoute);
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    super.didReplace(newRoute: newRoute, oldRoute: oldRoute);
    if (newRoute != null) {
      _log(newRoute, oldRoute);
    }
  }

  void _log(Route<dynamic> route, Route<dynamic>? previousRoute) {
    final toName = route.settings.name ?? _getRouteName(route);
    final fromName = previousRoute != null ? (previousRoute.settings.name ?? _getRouteName(previousRoute)) : null;

    Map<String, dynamic>? arguments;
    final args = route.settings.arguments;
    if (args != null) {
      try {
        if (args is Map) {
          arguments = Map<String, dynamic>.from(args);
        } else {
          arguments = {'raw_arguments': args.toString()};
        }
      } catch (_) {
        arguments = {'raw_arguments': 'Unparseable arguments'};
      }
    }

    ApiLogger.instance.logNavigation(
      fromRoute: fromName,
      toRoute: toName,
      arguments: arguments,
    );
  }

  String _getRouteName(Route<dynamic> route) {
    return route.settings.name ?? route.toString().replaceAll('Route', '');
  }
}
