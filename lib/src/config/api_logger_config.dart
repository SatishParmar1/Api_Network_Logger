import 'package:meta/meta.dart';
import '../storage/log_storage.dart';

/// Predefined duration helpers for local log auto-retention configuration.
class LogRetentionPreset {
  static const Duration threeDays = Duration(days: 3);
  static const Duration sevenDays = Duration(days: 7);
  static const Duration fourteenDays = Duration(days: 14);
  static const Duration oneMonth = Duration(days: 30);
  static const Duration threeMonths = Duration(days: 90);
  static const Duration custom = Duration.zero; // Signifies customized developer overrides
}

/// Configuration class defining the behavior of the [ApiLogger].
@immutable
class ApiLoggerConfig {
  /// How long logs are kept before being purged. Defaults to 30 days (1 month).
  final Duration retentionPeriod;

  /// Maximum request/response body size (in bytes) to capture. Oversized bodies are truncated.
  /// Defaults to 102400 bytes (100 KB).
  final int maxBodySize;

  /// List of request/response headers whose values must be redacted before saving.
  ///
  /// Matched ignoring case, `_` and `-`. Passing your own list replaces the defaults:
  /// Authorization, Proxy-Authorization, Cookie, Set-Cookie and common API key and token headers.
  final List<String> redactedHeaders;

  /// List of field names whose values must be redacted. Applies to bodies (JSON and form),
  /// URL parameters, error messages, route arguments and system traces.
  ///
  /// Matched ignoring case, `_` and `-`, so `access_token` also covers `accessToken`.
  /// Names match as a whole: `token` does not cover `access_token`.
  /// Passing your own list replaces the defaults below.
  final List<String> redactedFields;

  /// Remote server URL to push stored logs to when exporting on demand.
  final String? exportEndpoint;

  /// Optional authorization or client headers to pass to the [exportEndpoint].
  final Map<String, String>? exportHeaders;

  /// Enable/disable request body capture (for compliance/performance).
  final bool logRequestBody;

  /// Enable/disable response body capture (for compliance/performance).
  final bool logResponseBody;

  /// Capture offline connectivity sessions and track offline status on failed API requests.
  final bool logOfflineEvents;

  /// Track app page routing history dynamically using the integrated observer.
  final bool logNavigationEvents;

  /// Save memory and disk space by zlib-compressing bodies that exceed 10KB.
  final bool enableCompression;

  /// Whether to show the floating green debug button in debug and profile builds.
  /// Defaults to `false`. Release builds ignore it: pass `enableOverlay: true` to
  /// `ApiLoggerOverlay` if you really need the console there.
  final bool showOverlay;

  /// A developer-defined storage adapter overriding the default SQLite db implementation.
  final LogStorage? customStorage;

  const ApiLoggerConfig({
    this.retentionPeriod = LogRetentionPreset.oneMonth,
    this.maxBodySize = 100 * 1024,
    this.redactedHeaders = const [
      'Authorization',
      'Proxy-Authorization',
      'Cookie',
      'Set-Cookie',
      'X-Api-Key',
      'X-Auth-Token',
      'X-Access-Token',
      'X-Refresh-Token',
    ],
    this.redactedFields = const [
      'password',
      'passwd',
      'pwd',
      'passcode',
      'otp',
      'token',
      'access_token',
      'refresh_token',
      'id_token',
      'auth_token',
      'session_token',
      'secret',
      'client_secret',
      'private_key',
      'api_key',
      'authorization',
      'cvv',
      'cvc',
      'card_number',
    ],
    this.exportEndpoint,
    this.exportHeaders,
    this.logRequestBody = true,
    this.logResponseBody = true,
    this.logOfflineEvents = true,
    this.logNavigationEvents = true,
    this.enableCompression = true,
    this.showOverlay = false,
    this.customStorage,
  });

  /// Handy copyWith helper to support painless variations.
  ApiLoggerConfig copyWith({
    Duration? retentionPeriod,
    int? maxBodySize,
    List<String>? redactedHeaders,
    List<String>? redactedFields,
    String? exportEndpoint,
    Map<String, String>? exportHeaders,
    bool? logRequestBody,
    bool? logResponseBody,
    bool? logOfflineEvents,
    bool? logNavigationEvents,
    bool? enableCompression,
    bool? showOverlay,
    LogStorage? customStorage,
  }) {
    return ApiLoggerConfig(
      retentionPeriod: retentionPeriod ?? this.retentionPeriod,
      maxBodySize: maxBodySize ?? this.maxBodySize,
      redactedHeaders: redactedHeaders ?? this.redactedHeaders,
      redactedFields: redactedFields ?? this.redactedFields,
      exportEndpoint: exportEndpoint ?? this.exportEndpoint,
      exportHeaders: exportHeaders ?? this.exportHeaders,
      logRequestBody: logRequestBody ?? this.logRequestBody,
      logResponseBody: logResponseBody ?? this.logResponseBody,
      logOfflineEvents: logOfflineEvents ?? this.logOfflineEvents,
      logNavigationEvents: logNavigationEvents ?? this.logNavigationEvents,
      enableCompression: enableCompression ?? this.enableCompression,
      showOverlay: showOverlay ?? this.showOverlay,
      customStorage: customStorage ?? this.customStorage,
    );
  }
}
