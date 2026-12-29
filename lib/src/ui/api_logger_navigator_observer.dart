import 'package:flutter/widgets.dart';
import '../api_logger_base.dart';

/// A standard [NavigatorObserver] that transparently intercepts page transitions,
/// including going back, and logs them into local database history.
///
/// Simply add this observer to your MaterialApp/CupertinoApp's navigatorObservers list:
/// ```dart
/// MaterialApp(
///   navigatorObservers: [ApiLoggerNavigatorObserver()],
///   ...
/// )
/// ```
class ApiLoggerNavigatorObserver extends NavigatorObserver {
  /// Name of the routes the logger's own console opens. They are not logged.
  static const String consoleRouteName = 'api_network_logger_console';

  /// The route the user currently sees.
  Route<dynamic>? _topRoute;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPush(route, previousRoute);
    _topRoute = route;
    _log(route, previousRoute);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPop(route, previousRoute);
    _returnTo(previousRoute, from: route);
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didRemove(route, previousRoute);
    // Routes removed underneath the current screen change nothing for the user
    if (identical(route, _topRoute)) {
      _returnTo(previousRoute, from: route);
    }
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    super.didReplace(newRoute: newRoute, oldRoute: oldRoute);
    if (newRoute != null) {
      if (identical(oldRoute, _topRoute)) _topRoute = newRoute;
      _log(newRoute, oldRoute);
    }
  }

  void _returnTo(Route<dynamic>? route, {required Route<dynamic> from}) {
    _topRoute = route;
    if (route != null) {
      _log(route, from);
    }
  }

  void _log(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route.settings.name == consoleRouteName || previousRoute?.settings.name == consoleRouteName) return;

    final toName = route.settings.name ?? _getRouteName(route);
    final fromName = previousRoute != null ? (previousRoute.settings.name ?? _getRouteName(previousRoute)) : null;

    Map<String, dynamic>? arguments;
    final args = route.settings.arguments;
    if (args != null) {
      try {
        if (args is Map) {
          arguments = args.map((key, value) => MapEntry(key.toString(), value));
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

  /// Routes without a name are logged by type, e.g. `MaterialPageRoute<void>`. Their
  /// `toString()` also holds animation details that are different every time.
  String _getRouteName(Route<dynamic> route) {
    return route.settings.name ?? route.runtimeType.toString();
  }
}
