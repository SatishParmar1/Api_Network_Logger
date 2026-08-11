import 'dart:async';
import 'package:flutter/widgets.dart';
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:app_links/app_links.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:api_network_logger/api_network_logger.dart';

class ApiLoggerPicker {
  static void logImagePicker(XFile? file) {
    if (file == null) {
      ApiLogger.instance.logSystemTrace('picker', {'type': 'image', 'status': 'cancelled'});
      return;
    }
    ApiLogger.instance.logSystemTrace('picker', {
      'type': 'image',
      'status': 'selected',
      'file_name': file.name,
      'path': file.path,
    });
  }
}

class ApiLoggerShare {
  static void logShareText(String text, {String? subject}) {
    final preview = text.length > 100 ? '${text.substring(0, 100)}...' : text;
    ApiLogger.instance.logSystemTrace('share', {
      'type': 'text',
      'length': text.length,
      'preview': preview,
      'subject': subject,
      'timestamp': DateTime.now().toIso8601String(),
    });
  }

  static void logShareFiles(List<XFile> files, {String? text, String? subject}) {
    final filesMeta = files.map((f) => {
      'name': f.name,
      'mime_type': f.mimeType,
    }).toList();
    ApiLogger.instance.logSystemTrace('share', {
      'type': 'files',
      'count': files.length,
      'files': filesMeta,
      'text': text != null && text.length > 100 ? '${text.substring(0, 100)}...' : text,
      'subject': subject,
      'timestamp': DateTime.now().toIso8601String(),
    });
  }
}

class ApiLoggerScreenshot {
  static void logScreenshot(String currentRoute) {
    ApiLogger.instance.logSystemTrace('screenshot', {
      'timestamp': DateTime.now().toIso8601String(),
      'active_route': currentRoute,
    });
  }
}

class ApiLoggerWorkmanager {
  static void logTaskStart(String uniqueName, String taskName) {
    ApiLogger.instance.logSystemTrace('workmanager', {
      'status': 'started',
      'unique_name': uniqueName,
      'task_name': taskName,
      'timestamp': DateTime.now().toIso8601String(),
    });
  }

  static void logTaskSuccess(String uniqueName, String taskName) {
    ApiLogger.instance.logSystemTrace('workmanager', {
      'status': 'success',
      'unique_name': uniqueName,
      'task_name': taskName,
      'timestamp': DateTime.now().toIso8601String(),
    });
  }

  static void logTaskFailure(String uniqueName, String taskName, String error) {
    ApiLogger.instance.logSystemTrace('workmanager', {
      'status': 'failed',
      'unique_name': uniqueName,
      'task_name': taskName,
      'error': error,
      'timestamp': DateTime.now().toIso8601String(),
    });
  }
}

class AppLifecycleLogger extends WidgetsBindingObserver {
  AppLifecycleLogger._();
  static final AppLifecycleLogger instance = AppLifecycleLogger._();

  void start() {
    WidgetsBinding.instance.addObserver(this);
  }

  void stop() {
    WidgetsBinding.instance.removeObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    ApiLogger.instance.logSystemTrace('lifecycle', {
      'state': state.toString().split('.').last,
      'timestamp': DateTime.now().toIso8601String(),
    });
  }
}

class ApiLoggerCrashBridge {
  static Future<void> forwardBreadcrumbsToSentryAndFirebase() async {
    final trail = await ApiLogger.instance.getBreadcrumbTrail(limit: 15);
    for (final event in trail) {
      final message = '${event['type']} | ${event['title']} | ${event['subtitle']}';
      debugPrint('[CrashBridge Sentry] Add breadcrumb: $message');
      debugPrint('[CrashBridge Firebase] Log: $message');
    }
  }
}

class AppLinksLogger {
  AppLinksLogger._();
  static final AppLinksLogger instance = AppLinksLogger._();
  final _appLinks = AppLinks();
  StreamSubscription<Uri>? _subscription;

  void start() {
    _subscription?.cancel();
    _subscription = _appLinks.uriLinkStream.listen((uri) {
      ApiLogger.instance.logSystemTrace('deeplink', {
        'uri': uri.toString(),
        'path': uri.path,
        'query_params': uri.queryParameters,
        'timestamp': DateTime.now().toIso8601String(),
      });
    }, onError: (err) {
      debugPrint('[AppLinksLogger] Error capturing deep link: $err');
    });
  }

  void stop() {
    _subscription?.cancel();
    _subscription = null;
  }
}

class ApiLoggerLocation {
  static Future<void> logLocationFetch({bool optInCoords = false}) async {
    try {
      final permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
        ApiLogger.instance.logSystemTrace('location', {
          'status': 'denied_permission',
          'permission': permission.toString().split('.').last,
          'timestamp': DateTime.now().toIso8601String(),
        });
        return;
      }

      final position = await Geolocator.getCurrentPosition();
      ApiLogger.instance.logSystemTrace('location', {
        'status': 'success',
        'permission': permission.toString().split('.').last,
        'coordinates': optInCoords ? {'lat': position.latitude, 'lng': position.longitude} : 'opted_out',
        'accuracy': position.accuracy,
        'timestamp': DateTime.now().toIso8601String(),
      });
    } catch (e) {
      ApiLogger.instance.logSystemTrace('location', {
        'status': 'failed',
        'error': e.toString(),
        'timestamp': DateTime.now().toIso8601String(),
      });
    }
  }
}

class ApiLoggerPermission {
  static void logPermissionRequest(Permission permission, PermissionStatus status) {
    ApiLogger.instance.logSystemTrace('permission', {
      'permission': permission.toString().split('.').last,
      'status': status.toString().split('.').last,
      'timestamp': DateTime.now().toIso8601String(),
    });
  }
}

class ConnectivityLogger {
  ConnectivityLogger._();
  static final instance = ConnectivityLogger._();
  StreamSubscription<List<ConnectivityResult>>? _subscription;

  void start() {
    _subscription = Connectivity().onConnectivityChanged.listen((results) {
      ApiLogger.instance.logSystemTrace('connectivity', {
        'status': results.map((r) => r.name).join(','),
        'timestamp': DateTime.now().toIso8601String(),
      });
    });
  }

  void stop() {
    _subscription?.cancel();
  }
}
