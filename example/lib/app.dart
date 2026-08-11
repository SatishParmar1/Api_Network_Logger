import 'package:flutter/material.dart';
import 'package:api_network_logger/api_network_logger.dart';
import 'home/home_screen.dart';
import 'logs/logs_section.dart';
import 'state_management/bloc_demo/bloc_demo_screen.dart';
import 'state_management/riverpod_demo/riverpod_demo_screen.dart';
import 'state_management/provider_demo/provider_demo_screen.dart';
import 'network/dio_demo_screen.dart';
import 'network/http_demo_screen.dart';
import 'network/retrofit_demo_screen.dart';
import 'network/chopper_demo_screen.dart';
import 'network/graphql_demo_screen.dart';
import 'network/websocket_demo_screen.dart';
import 'network/manual_logging_demo_screen.dart';
import 'routing/navigator_demo_screen.dart';
import 'routing/gorouter_demo_screen.dart';
import 'routing/autoroute_demo_screen.dart';
import 'data_layer/redaction_demo_screen.dart';
import 'data_layer/retention_demo_screen.dart';
import 'data_layer/query_api_demo_screen.dart';
import 'device_features/picker_demo_screen.dart';
import 'device_features/share_demo_screen.dart';
import 'device_features/location_demo_screen.dart';
import 'device_features/permission_demo_screen.dart';
import 'device_features/connectivity_demo_screen.dart';
import 'device_features/deep_link_demo_screen.dart';
import 'system/lifecycle_demo_screen.dart';
import 'system/workmanager_demo_screen.dart';
import 'system/crash_demo_screen.dart';
import 'system/heatmap_demo_screen.dart';

class ExampleApp extends StatelessWidget {
  const ExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Tractal DevConsole Sandbox',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        fontFamily: 'system-ui',
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF2CAC5C),
          primary: const Color(0xFF2563EB),
          secondary: const Color(0xFF38BDF8),
          surface: const Color(0xFFF8FAFC),
        ),
        scaffoldBackgroundColor: const Color(0xFFF1F5F9),
      ),
      builder: (context, child) => ApiLoggerOverlay(child: HeatmapListener(child: child!)),
      navigatorObservers: [ApiLoggerNavigatorObserver()],
      home: const HomeScreen(),
      routes: {
        '/bloc_demo': (context) => const BlocDemoScreen(),
        '/riverpod_demo': (context) => const RiverpodDemoScreen(),
        '/provider_demo': (context) => const ProviderDemoScreen(),
        '/dio_demo': (context) => const DioDemoScreen(),
        '/http_demo': (context) => const HttpDemoScreen(),
        '/retrofit_demo': (context) => const RetrofitDemoScreen(),
        '/chopper_demo': (context) => const ChopperDemoScreen(),
        '/graphql_demo': (context) => const GraphqlDemoScreen(),
        '/websocket_demo': (context) => const WebSocketDemoScreen(),
        '/manual_demo': (context) => const ManualLoggingDemoScreen(),
        '/navigator_demo': (context) => const NavigatorDemoScreen(),
        '/gorouter_demo': (context) => const GoRouterDemoScreen(),
        '/autoroute_demo': (context) => const AutoRouteDemoScreen(),
        '/redaction_demo': (context) => const RedactionDemoScreen(),
        '/retention_demo': (context) => const RetentionDemoScreen(),
        '/query_demo': (context) => const QueryApiDemoScreen(),
        '/picker_demo': (context) => const PickerDemoScreen(),
        '/share_demo': (context) => const ShareDemoScreen(),
        '/location_demo': (context) => const LocationDemoScreen(),
        '/permission_demo': (context) => const PermissionDemoScreen(),
        '/connectivity_demo': (context) => const ConnectivityDemoScreen(),
        '/deeplink_demo': (context) => const DeepLinkDemoScreen(),
        '/lifecycle_demo': (context) => const LifecycleDemoScreen(),
        '/workmanager_demo': (context) => const WorkmanagerDemoScreen(),
        '/crash_demo': (context) => const CrashDemoScreen(),
        '/heatmap_demo': (context) => const HeatmapDemoScreen(),
        '/db_viewer': (context) => const DatabaseViewerScreen(),
      },
    );
  }
}
