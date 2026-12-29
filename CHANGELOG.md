## 2.0.1

**Security**

* `access_token`, `refresh_token`, `id_token` and other common secrets are now redacted by default. Names match ignoring case, `_` and `-`.
* Secrets are now also redacted in bodies cut at `maxBodySize`, form bodies, URLs, error messages, route arguments and system traces.
* `showOverlay: true` no longer shows the debug console in release builds. Pass `enableOverlay: true` to `ApiLoggerOverlay` if you need it there.

**Fixed**

* Logs no longer overwrite each other: records now use random UUIDs. Use the new `ApiLogger.newLogId()` for entries you build yourself.
* Route arguments and system traces that contain objects, dates or enums are no longer lost.
* On web, and on Windows and Linux without `sqflite_common_ffi`, logs are now kept in memory (`InMemoryLogStorage`) with a printed warning. Before, they were silently dropped.
* Status filters cover every 2xx, 4xx and 5xx code, and there is a new 3xx filter.
* `ApiLoggerNavigatorObserver` tracks going back and removed routes, so `currentRoute` and heatmap taps belong to the right screen. Going back adds a navigation log.
* `HttpApiLoggerClient` passes responses through as they arrive, so live streams and large downloads work. The logged duration now includes receiving the body.
* Timeouts, refused connections and connection resets are no longer marked as offline.
* The console opens without `navigatorKey`, loads logs in pages, and no longer throws when closed while loading.
* Long route names no longer overflow in the console, and the console title fits on small phones.
* Routes without a name are logged by type, e.g. `MaterialPageRoute<void>`, instead of a long text that changed every time.
* Search finds text inside compressed bodies, and treats `%` and `_` as normal characters.
* README no longer describes features that do not exist.

## 2.0.0

* **Visual Tap Heatmap Engine**: Capture and plot absolute coordinates dynamically layered onto a simulated visual smartphone viewport. Supports page-specific filtering, keyword search on routes, and timeframe filters.
* **Unified Chronological Breadcrumbs**: Merges API, navigation page transitions, and structured system diagnostics into a single chronological timeline.
* **Pre-Storage SQLite V3 Migration**: Raised DB schema to version 3 with backwards-compatible upgrade paths to support heatmap tables.
* **Interactive Sandbox Control Panel**: Rebuilt the example app with an E2E diagnostics grid testing image/file pickers, shares, geofetches, permissions, and background tasks.
* **Strict Decoupled Standalone Adapters**: Extracted all third-party ecosystem dependencies from the core package's `pubspec.yaml`, maintaining zero package bloat for publishable releases.
* **Complete Example Rebuild**: Structured the single 4,300-line sandbox file into clean modular pages (Bloc/Riverpod/Provider state observers, network clients, custom routers, data layers, system tracers, and shared scaffold components).

## 1.1.0

* **Visual & UI Modernization**: Replaced `.withOpacity(...)` with standard, backward-compatible `.withAlpha(...)` transformations, eliminating all deprecation warnings on the latest Flutter SDKs.
* **Improved Dependency Compatibility**: Raised minimum constraints of `dio` to `^5.3.0` to guarantee compilation safety during pub downgrade validations.
* **Enhanced Example Application**: Added an interactive, user-friendly programmatic DB logs view with full real-time telemetry stats and real-time settings hooks.
* **Spotless Code Quality**: Cleared all remaining lints, warnings, and compiler suggestions, achieving 100% test-suite green.

## 1.0.0

* Initial stable release of `api_network_logger`.
* Features full transparent logging for Dio interceptors and HTTP clients.
* Automatic PII redaction and sensitive credentials scrubbing prior to storage.
* Local SQLite storage engine with database lock-queue and structured transaction indexing.
* Dynamic navigation page routing transitions logging using `ApiLoggerNavigatorObserver`.
* Sane auto-retention cleanup and offline-connectivity failure logger.
* Gorgeous, glassmorphic, visual debugging floating console widget.
