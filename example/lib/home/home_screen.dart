import 'package:flutter/material.dart';
import '../../logs/logs_section.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      appBar: AppBar(
        title: Row(
          children: [
            const Icon(Icons.hub_rounded, color: Color(0xFF2CAC5C)),
            const SizedBox(width: 8),
            const Flexible(
              child: Text(
                'api_network_logger',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF0F172A)),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(color: const Color(0xFF2CAC5C).withAlpha(30), borderRadius: BorderRadius.circular(6)),
              child: const Text('v2.0.1 · Live Demo', style: TextStyle(color: Color(0xFF2CAC5C), fontWeight: FontWeight.bold, fontSize: 9)),
            ),
          ],
        ),
        backgroundColor: Colors.white,
        elevation: 0,
      ),
      body: Stack(
        children: [
          SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 80),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Hero Section Card
                _buildHeroCard(context),
                const SizedBox(height: 24),

                // Grid list of features grouped by Category Header
                _buildCategoryHeader('🧩 STATE MANAGEMENT'),
                const SizedBox(height: 8),
                _buildRow([
                  _buildFeatureCard(context, 'Bloc Observer', 'Logs bloc state transitions', Icons.alt_route_rounded, '/bloc_demo'),
                  _buildFeatureCard(context, 'Riverpod Obs', 'Logs provider modifications', Icons.donut_large_rounded, '/riverpod_demo'),
                ]),
                const SizedBox(height: 8),
                _buildFeatureCard(context, 'Provider Obs', 'Logs ChangeNotifier states', Icons.share_location_rounded, '/provider_demo'),
                const SizedBox(height: 24),

                _buildCategoryHeader('🌐 NETWORK CLIENTS'),
                const SizedBox(height: 8),
                _buildRow([
                  _buildFeatureCard(context, 'Dio Client', 'GET, POST and timeouts', Icons.cloud_done_rounded, '/dio_demo'),
                  _buildFeatureCard(context, 'HTTP Client', 'Standard http wrapper', Icons.cloud_download_rounded, '/http_demo'),
                ]),
                const SizedBox(height: 8),
                _buildRow([
                  _buildFeatureCard(context, 'Retrofit', 'Dio-backed retrofit', Icons.settings_input_component_rounded, '/retrofit_demo'),
                  _buildFeatureCard(context, 'Chopper', 'Chopper Interceptors', Icons.settings_bluetooth_rounded, '/chopper_demo'),
                ]),
                const SizedBox(height: 8),
                _buildRow([
                  _buildFeatureCard(context, 'GraphQL', ' Trevors Countries query', Icons.code_rounded, '/graphql_demo'),
                  _buildFeatureCard(context, 'WebSockets', 'Frames transmission logs', Icons.sync_alt_rounded, '/websocket_demo'),
                ]),
                const SizedBox(height: 8),
                _buildFeatureCard(context, 'Manual Ingestion', 'Direct API logs logging fallback', Icons.text_snippet_rounded, '/manual_demo'),
                const SizedBox(height: 24),

                _buildCategoryHeader('🧭 ROUTING & NAV'),
                const SizedBox(height: 8),
                _buildRow([
                  _buildFeatureCard(context, 'Navigator 1.0', 'Observer transition logs', Icons.navigation_rounded, '/navigator_demo'),
                  _buildFeatureCard(context, 'GoRouter', 'Redirect coordinate mapping', Icons.explore_rounded, '/gorouter_demo'),
                ]),
                const SizedBox(height: 8),
                _buildFeatureCard(context, 'AutoRoute', 'Custom AutoRoute mapping', Icons.map_rounded, '/autoroute_demo'),
                const SizedBox(height: 24),

                _buildCategoryHeader('🗄️ DATA & STORAGE'),
                const SizedBox(height: 8),
                _buildRow([
                  _buildFeatureCard(context, 'Redactor Demo', 'Verify credential scrubbing', Icons.security_rounded, '/redaction_demo'),
                  _buildFeatureCard(context, 'Retention Policy', 'Preset switches & purges', Icons.cleaning_services_rounded, '/retention_demo'),
                ]),
                const SizedBox(height: 8),
                _buildFeatureCard(context, 'Query API Builder', 'Build and run custom queries', Icons.storage_rounded, '/query_demo'),
                const SizedBox(height: 24),

                _buildCategoryHeader('📱 DEVICE HARDWARE'),
                const SizedBox(height: 8),
                _buildRow([
                  _buildFeatureCard(context, 'Picker Logs', 'Logs image/file metadata', Icons.photo_library_rounded, '/picker_demo'),
                  _buildFeatureCard(context, 'Share Logs', 'share_plus shared previews', Icons.share_rounded, '/share_demo'),
                ]),
                const SizedBox(height: 8),
                _buildRow([
                  _buildFeatureCard(context, 'Geolocator', 'Logs fetching geocoordinates', Icons.location_on_rounded, '/location_demo'),
                  _buildFeatureCard(context, 'Permissions', 'Logs camera/notify requests', Icons.camera_alt_rounded, '/permission_demo'),
                ]),
                const SizedBox(height: 8),
                _buildRow([
                  _buildFeatureCard(context, 'Connectivity', 'Offline/online indicators', Icons.wifi_off_rounded, '/connectivity_demo'),
                  _buildFeatureCard(context, 'Deep Links', 'Captures incoming URIs', Icons.link_rounded, '/deeplink_demo'),
                ]),
                const SizedBox(height: 24),

                _buildCategoryHeader('⚙️ SYSTEM & DIAGNOSTICS'),
                const SizedBox(height: 8),
                _buildRow([
                  _buildFeatureCard(context, 'Lifecycle State', 'Logs backgrounding transitions', Icons.hourglass_empty_rounded, '/lifecycle_demo'),
                  _buildFeatureCard(context, 'Workmanager', 'Background tasks lifecycle', Icons.schedule_rounded, '/workmanager_demo'),
                ]),
                const SizedBox(height: 8),
                _buildRow([
                  _buildFeatureCard(context, 'Crash Simulation', 'Triggers battery/RAM snap', Icons.bug_report_rounded, '/crash_demo'),
                  _buildFeatureCard(context, 'Heatmap Plots', 'Proportional tap plots', Icons.ads_click_rounded, '/heatmap_demo'),
                ]),
              ],
            ),
          ),

          // Persistent Floating Button
          Positioned(
            bottom: 20,
            left: 20,
            right: 20,
            child: ElevatedButton.icon(
              icon: const Icon(Icons.assessment_rounded),
              label: const Text('View All Live Logs', style: TextStyle(fontWeight: FontWeight.bold)),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0F172A),
                foregroundColor: Colors.white,
                minimumSize: const Size(double.infinity, 50),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              onPressed: () {
                Navigator.pushNamed(context, '/db_viewer');
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryHeader(String title) {
    return Text(
      title,
      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Color(0xFF64748B), letterSpacing: 1.2),
    );
  }

  Widget _buildRow(List<Widget> children) {
    return Row(
      children: [
        Expanded(child: children[0]),
        const SizedBox(width: 8),
        Expanded(child: children[1]),
      ],
    );
  }

  Widget _buildFeatureCard(BuildContext context, String title, String desc, IconData icon, String route) {
    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: Colors.black12)),
      child: InkWell(
        onTap: () => Navigator.pushNamed(context, route),
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: const Color(0xFF2CAC5C), size: 22),
              const SizedBox(height: 8),
              Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF0F172A))),
              const SizedBox(height: 2),
              Text(desc, style: const TextStyle(fontSize: 10, color: Color(0xFF64748B)), maxLines: 1, overflow: TextOverflow.ellipsis),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeroCard(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.black12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Tractal DevConsole Sandbox',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
          ),
          const SizedBox(height: 6),
          const Text(
            'Test and trace every single supported network client, router observer, and hardware telemetry package inside our zero-dependency ecosystem.',
            style: TextStyle(fontSize: 11.5, color: Color(0xFF64748B), height: 1.4),
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            icon: const Icon(Icons.analytics_outlined, size: 16),
            label: const Text('Launch Diagnostics', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF2CAC5C),
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () {
              Navigator.pushNamed(context, '/db_viewer');
            },
          ),
        ],
      ),
    );
  }
}
