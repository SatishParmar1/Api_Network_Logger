# 🛠️ ApiNetworkLogger - Internal Package Developer Guide

Welcome to the internal engineering guide for `api_network_logger`. This document serves as the authoritative blueprint of the package architecture, data pipeline, design decisions, and future extensions.

---

## 🏗️ 1. Architecture Overview

The package follows a modular, decoupled design to guarantee swappable persistence layers, minimal runtime overhead, and absolute thread safety.

```
       [ HTTP Clients / Adapters ] (Dio / Http)
                   │
                   ▼ (Interception)
        [ Redactor Security Scrub ] (PII redacting)
                   │
                   ▼
        [ ApiLogger Central Hub ] (Singleton Coordinator)
          │                 │
          ▼ (Routes)        ▼ (API Payload)
    [ Navigator Observer ]   [ SqfliteLogStorage Engine ]
                                  │
                                  ▼ (Dart Lock-Queue)
                           [ sqlite3 DB File ]
```

### Core Components
1. **`ApiLogger` (Coordinator Singleton)**:
   The central coordination hub. Exposes initialization APIs, holds the active `ApiLoggerConfig` configuration context, exposes standard programmatic query methods, and coordinates purging/cleanup operations.
2. **`LogStorage` (Abstract Contract)**:
   Defines the storage engine contract. Keeps the database implementation fully swappable (e.g. SQLite, Hive, or Hive-based caches).
3. **`SqfliteLogStorage` (SQLite Implementation)**:
   The default production-ready storage engine. Stores API requests, page routes, and system telemetry traces.
4. **Adapters & Interceptors**:
   Wrappers that intercept and serialize raw requests and responses into `ApiLogEntry` payloads.

---

## 🔒 2. Transactional Lock-Queue Concurrency

### The Problem
When firing simultaneous concurrent network requests (e.g., `Future.wait`), multiple threads attempt to write to SQLite concurrently. SQLite natively operates with locking states, and concurrent transactions on unbuffered connections will throw `Database is locked` exceptions or corrupt file states.

### The Solution: Dart-Level FIFO Lock Queue
We employ an asynchronous FIFO (First-In, First-Out) locks pipeline natively inside `SqfliteLogStorage`. Every write is queued sequentially behind a persistent `Future` lock pointer. Reads go straight to the database:

```dart
Future<void> _lock = Future.value();

Future<T> _enqueue<T>(Future<T> Function() action) {
  final completer = Future<T>.sync(() {
    final result = _lock.then((_) => action(), onError: (e, stack) {
      developer.log('API Logger: Lock operation error: $e', error: e, stackTrace: stack);
      return action();
    });
    return result;
  });
  _lock = completer.then((_) => null, onError: (_) => null);
  return completer;
}
```

### Why this is brilliant:
* **Zero Locking Errors**: Guaranteed sequential execution of writes on SQLite.
* **Non-blocking App execution**: App threads dispatch logging futures asynchronously and return immediately — the logging operations execute sequentially in the background without affecting layout frames.

---

## 🤐 3. Pre-Storage Security Redaction (Data Scrubbing)

Privacy is first-class. The package scrubs high-risk PII (Personally Identifiable Information) before payloads ever reach disk, preventing leaks on root/jailbreak devices.

### Processing Pipeline
1. **Names**: `redactedFields` and `redactedHeaders` are compared ignoring case, `_` and `-`. They match whole names only.
2. **Header Scrub**: Values of matching headers are replaced with `[REDACTED]`. URLs in other headers (e.g. `Location`) are scrubbed too.
3. **JSON Body Scrub**: Valid JSON is decoded and walked recursively, including JSON stored inside strings.
4. **Text Scrub**: Everything that is not valid JSON goes through a scanner that needs no decoding. This matters because bodies are cut at `maxBodySize` *before* redaction (so huge bodies are never decoded), and a cut body is no longer valid JSON. The same scanner handles form bodies, URLs, error messages and printed objects.
5. **Route arguments and system traces**: `Redactor.redactMap` first turns objects, dates and enums into JSON-safe values, so a record is never lost because it cannot be encoded.

When you change the redactor, extend `test/security_redaction_coverage_test.dart`. It covers cuts in the middle of a secret, nested values and escaped JSON.

```dart
// Simplified version of step 3
dynamic redactJson(dynamic json, List<String> redactKeys) {
  if (json is Map) {
    return json.map((k, v) {
      if (redactKeys.contains(k.toString().toLowerCase())) {
        return MapEntry(k, '[REDACTED]');
      }
      return MapEntry(k, redactJson(v, redactKeys));
    });
  }
  if (json is List) {
    return json.map((item) => redactJson(item, redactKeys)).toList();
  }
  return json;
}
```

---

## 📦 4. Compression & Truncation Pipeline

To optimize physical disk space, the package employs a smart serialization flow:

1. **Size Detection**: Content-Type headers are parsed. If binary mime-types (e.g., images, multipart file arrays) are detected, body payloads are mapped to `[Binary Content: image/png - 23.4 KB]` instead of raw strings.
2. **Truncation Threshold**: If a body text payload exceeds `maxBodySize` (default: 100KB), it is truncated, and a `\n\n[truncated: N bytes omitted]` label is appended.
3. **ZLib Compression (Blob Caching)**:
   If the aggregate size of the request and response body exceeds **10KB**, `isCompressed` flag is toggled to `true`. Payloads are converted to bytes, compressed using **ZLib compression**, and written to the DB as `BLOB` fields. Under 10KB, they are stored as plain text `TEXT` fields to skip compression overhead on tiny payloads.
   SQLite cannot search inside compressed bodies, so `getApiLogs(searchQuery: ...)` unpacks and checks those rows in Dart, 50 at a time.

---

## 📈 5. Telemetry Tracking

The package captures comprehensive device metrics divided into static and dynamic dimensions.

| Dimension | Metric | Source | Frequency |
| :--- | :--- | :--- | :--- |
| **Static** | App Version, Build Number, App Name | `package_info_plus` | Once on Init |
| **Static** | Device OS, Sdk, Manufacturer, Model | `device_info_plus` | Once on Init |
| **Static** | Physical CPU Cores, Total Memory | `system_info2` | Once on Init |
| **Dynamic**| Battery Level, Battery Status | `battery_plus` | Init & Error |
| **Dynamic**| Free Memory, Virtual Memory stats | `system_info2` | Init & Error |

> 🧠 **Developer Directive**: Optional telemetry packages (`package_info_plus`, `device_info_plus`, `system_info2`, `battery_plus`) are **NOT** added directly into the package's dependencies to keep the package lightweight and publishable with zero third-party dependencies. Instead, tracking wrappers are registered natively in the application layer and map telemetry outputs directly into the DB storage using:
> `ApiLogger.instance.logSystemTrace(eventType, data)`

### 🌐 Ecosystem Event Trace Mappings (eventType)

Every major ecosystem action is safely mapped as a structured `SystemTraceLog` inside the `system_traces` table. Here is the canonical list of standard event types and their metadata payloads:

| Event Type (`eventType`) | Target Package | Captured Metadata Payload |
| :--- | :--- | :--- |
| `'picker'` | `image_picker`, `file_picker` | Event status (selected/cancelled), file names, extensions, path descriptors (never raw file bytes). |
| `'share'` | `share_plus` | Share category (text/files), preview of text, shared file names and extensions (never the raw files). |
| `'screenshot'` | Native callbacks | Recorded timestamp, active page route context at the exact moment of screenshot capture. |
| `'workmanager'` | `workmanager` | Background task lifecycle states (`started`, `success`, `failed`), task name, and failure exceptions. |
| `'lifecycle'` | WidgetsBinding | Application foreground, background, resumed, and paused state transitions. |
| `'deeplink'` | `app_links`, `uni_links` | Complete incoming Deep Link URI, path queries, and query parameters. |
| `'location'` | `geolocator`, `location` | Permission state checks, geofetch statuses (`success`/`failed`), and opt-in coordinates (zero permission popups are triggered). |
| `'permission'` | `permission_handler` | Specific permission requested, user response status (`granted`, `denied`, `permanently_denied`). |

---

## 💾 6. Database Schema Design (SQLite V3)

### Table: `api_logs`
* `id` (TEXT PRIMARY KEY) — Random UUID from `generateLogId()`. Inserting an existing ID replaces the row, so IDs must never be short or time-based.
* `method` (TEXT) — Uppercase HTTP Method (GET, POST, etc.).
* `url` (TEXT) — Fully qualified destination URL.
* `request_headers` (TEXT) — JSON-encoded key-value headers.
* `request_body` (BLOB/TEXT) — Plain string, or Zlib compressed bytes.
* `status_code` (INTEGER) — HTTP response code.
* `response_headers` (TEXT) — JSON-encoded key-value headers.
* `response_body` (BLOB/TEXT) — Plain string, or Zlib compressed bytes.
* `duration_ms` (INTEGER) — Total round-trip latency.
* `error` (TEXT) — Error stack trace on exceptions.
* `timestamp` (TEXT) — ISO8601 recorded date.
* `is_offline` (INTEGER) — Connection status flag.
* `is_compressed` (INTEGER) — Compression indicator flag.
* `device_context` (TEXT) — Stringified context properties.

### Table: `navigation_logs`
* `id` (TEXT PRIMARY KEY) — Unique trace ID.
* `from_route` (TEXT) — Origin route name.
* `to_route` (TEXT) — Destination route name.
* `arguments` (TEXT) — Stringified argument map payload.
* `timestamp` (TEXT) — ISO8601 recorded date.

### Table: `system_traces`
* `id` (TEXT PRIMARY KEY) — Unique trace ID.
* `event_type` (TEXT) — Event name (`init`, `error_crash`, `custom`).
* `data` (TEXT) — Stringified JSON telemetry snapshot.
* `timestamp` (TEXT) — ISO8601 recorded date.

### Table: `heatmap_events`
* `id` (TEXT PRIMARY KEY) — Unique tap transaction ID.
* `x` (REAL) — Pointer Down X absolute coordinate.
* `y` (REAL) — Pointer Down Y absolute coordinate.
* `screen_width` (REAL) — Physical context layout width.
* `screen_height` (REAL) — Physical context layout height.
* `route` (TEXT) — Captured active screen route name.
* `timestamp` (TEXT) — ISO8601 recorded date.

---

## 🎛️ 6.5. Central Singleton API Reference & Functions Table

Every public API offered by the `ApiLogger` singleton is mapped below:

| Function | Signature / Parameter Variations | Return Type | Description |
| :--- | :--- | :--- | :--- |
| **`init`** | `({ApiLoggerConfig? config})` | `Future<void>` | Initializes the singleton, registers default retention policies, and opens SQLite connections. |
| **`logApi`** | `(ApiLogEntry entry)` | `Future<void>` | Ingests and sanitizes an API request/response. Evaluates recursive redactions and zlib body compression. |
| **`logNavigation`** | `({String? fromRoute, required String toRoute, Map<String, dynamic>? arguments})` | `Future<void>` | Records route transition details and arguments in history, dynamically updating the `currentRoute` getter. |
| **`logSystemTrace`** | `(String eventType, Map<String, dynamic> data)` | `Future<void>` | Records structured telemetry entries (such as crashes, background tasks, geolocation permission checks, battery, RAM profiles). |
| **`logHeatmapEvent`** | `({required double x, required double y, required double screenWidth, required double screenHeight, required String route, required DateTime timestamp})` | `Future<void>` | Stores absolute screen coordinates and layout aspect boundaries to compute proportional visual heatmap plots. |
| **`getApiLogs`** | `({DateTime? from, DateTime? to, String? method, List<int>? statusCodes, String? searchQuery, int? minDurationMs, bool? hasError, int? limit, int? offset})` | `Future<List<ApiLogEntry>>` | Parameters-driven query for REST logs. Full-text search queries cover URLs, stringified bodies, and exceptions. |
| **`getNavigationLogs`** | `({DateTime? from, DateTime? to, int? limit, int? offset})` | `Future<List<NavigationLog>>` | Queries logged page routing transitions chronologically. |
| **`getSystemTraces`** | `({DateTime? from, DateTime? to, int? limit, int? offset})` | `Future<List<SystemTraceLog>>` | Queries chronological structured system diagnostics, lifecycles, and uncaught crash snapshots. |
| **`getHeatmapEvents`** | `({String? route, DateTime? from, DateTime? to, int? limit, int? offset})` | `Future<List<HeatmapEvent>>` | Queries pointer-down coordinate events. Supports filtering by destination page route. |
| **`getBreadcrumbTrail`**| `({int limit = 15})` | `Future<List<Map<String, dynamic>>>` | Aggregates and merges API, navigation, and system logs into a single chronological timeline list. |
| **`cleanup`** | `()` | `Future<void>` | Manually triggers vacuum purges and file cleanups matching the standard log retention presets. |
| **`clearAll`** | `()` | `Future<void>` | Drops all database tables and clears SQLite log histories safely. |
| **`clearHeatmapEvents`**| `({DateTime? before, String? route})` | `Future<void>` | Deletes specific user tap coordinate logs based on time ranges and/or screen routes. |

---

## 🚀 7. Troubleshooting & Verification

For verifying compilation and testing changes inside the repository:

1. **Static Analysis**: Run `flutter analyze` at both root and example directories.
2. **Testing Suite**: Run `flutter test` at both root and example directories. `test/sqlite_storage_test.dart` runs against a real SQLite file through `sqflite_common_ffi`.
3. **Database Versioning (V3 Migration)**: If upgrading from V2 to V3, `_onUpgrade` automatically registers `tableHeatmapEvents` and instantiates its indices without dropping user records.
4. **DB Verification**: Open programmatic viewer at route `/db_viewer` using the bottom sheet developer console.
