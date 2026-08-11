# Tractal DevConsole Sandbox Example

This directory is a complete, modular Flutter application showcasing the programmatic tracking and debugging capabilities of `api_network_logger`.

## 📁 Folder Structure

```
lib/
├── main.dart                  # Startup hooks wiring all observers and telemetry trackers
├── app.dart                  # MaterialApp definition mapping all feature routes
├── home/
│   └── home_screen.dart      # Beautiful SaaS-style category grid dashboard
├── state_management/         # Scoped State Observers
│   ├── bloc_demo/            # BlocObserver counters
│   ├── riverpod_demo/        # ProviderObserver counters
│   └── provider_demo/        # ChangeNotifier counters
├── network/                  # Rest & Payload Clients
│   ├── dio_demo_screen.dart
│   ├── http_demo_screen.dart
│   ├── retrofit_demo_screen.dart
│   ├── chopper_demo_screen.dart
│   ├── graphql_demo_screen.dart
│   ├── websocket_demo_screen.dart
│   └── manual_logging_demo_screen.dart  # Direct ApiLogEntry manual insertion fallback
├── routing/                  # Navigation Observers
│   ├── navigator_demo_screen.dart
│   ├── gorouter_demo_screen.dart
│   └── autoroute_demo_screen.dart
├── data_layer/               # Database Controls
│   ├── redaction_demo_screen.dart       # PII redaction inspector
│   ├── retention_demo_screen.dart       # Live preset switches & manual purge vacuums
│   └── query_api_demo_screen.dart       # Custom query builder
├── device_features/          # Hardware Integration
│   ├── picker_demo_screen.dart
│   ├── share_demo_screen.dart
│   ├── location_demo_screen.dart
│   ├── permission_demo_screen.dart
│   ├── connectivity_demo_screen.dart
│   └── deep_link_demo_screen.dart
├── system/                   # Core Diagnostics
│   ├── lifecycle_demo_screen.dart
│   ├── workmanager_demo_screen.dart
│   ├── crash_demo_screen.dart
│   └── heatmap_demo_screen.dart
├── logs/
│   └── logs_section.dart     # Central logs visualizer and database inspector
└── shared/
    ├── demo_scaffold.dart    # Shared filtering toolbars and view actions
    └── theme.dart            # Typography and color palettes
```

## 🛠️ Key Design Guidelines

1. **Zero-Dependency Core Package**: We maintain **zero external telemetry dependencies** inside our root core package. Adapters reside inside the `example` application or the copy-paste guides, keeping the central logging library completely lightweight, fast, and publishable.
2. **Proportional Coordinates Mapping**: Heatmap tap coordinates are scaled dynamically by comparing the device's physical bounds against the simulated visual smartphone viewport.
3. **Pre-Storage Data Redaction**: Auth cookies, credentials, and passwords are recursively replaced with `[REDACTED]` prior to SQLite database writes.
