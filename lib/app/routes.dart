import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/ai_analysis/presentation/ai_analysis_screen.dart';
import '../features/ai_analysis/presentation/image_analysis_screen.dart';
import '../features/ar_visualization/presentation/ar_view_screen.dart';
import '../features/authentication/application/auth_providers.dart';
import '../features/authentication/presentation/forgot_password_screen.dart';
import '../features/authentication/presentation/login_screen.dart';
import '../features/authentication/presentation/splash_screen.dart';
import '../features/dashboard/presentation/dashboard_screen.dart';
import '../features/history/presentation/history_screen.dart';
import '../features/hse_risk/presentation/action_form_screen.dart';
import '../features/hse_risk/presentation/hse_screen.dart';
import '../features/hse_risk/presentation/zone_detail_screen.dart';
import '../features/network_map/presentation/drawing_calibration_screen.dart';
import '../features/reports/presentation/reports_screen.dart';
import '../features/network_map/presentation/network_form_screen.dart';
import '../features/network_map/presentation/network_map_screen.dart';
import '../features/network_map/presentation/networks_list_screen.dart';
import '../features/scanner/presentation/annotation_editor_screen.dart';
import '../features/scanner/presentation/capture_screen.dart';
import '../features/scanner/presentation/media_viewer_screen.dart';
import '../features/scanner/presentation/session_detail_screen.dart';
import '../features/settings/presentation/settings_screen.dart';
import '../features/sites/presentation/site_form_screen.dart';
import '../features/sites/presentation/sites_screen.dart';
import '../features/settings/presentation/user_management_screen.dart';
import '../models/app_user.dart';
import '../models/geo.dart';

abstract final class AppRoutes {
  static const splash = '/splash';
  static const login = '/login';
  static const forgotPassword = '/forgot-password';
  static const dashboard = '/dashboard';
  static const settings = '/dashboard/settings';
  static const users = '/dashboard/settings/users';
  static const sites = '/dashboard/sites';
  static const newSite = '/dashboard/sites/new';
  static const history = '/dashboard/history';
  static String session(String siteId, String sessionId) =>
      '/dashboard/history/$siteId/$sessionId';
  static String capture(String siteId, String sessionId) =>
      '${session(siteId, sessionId)}/capture';
  static String media(String siteId, String sessionId, String imageId) =>
      '${session(siteId, sessionId)}/media/$imageId';
  static String annotate(String siteId, String sessionId, String imageId) =>
      '${media(siteId, sessionId, imageId)}/annotate';
  static String analysis(String siteId, String sessionId, String imageId) =>
      '${media(siteId, sessionId, imageId)}/analysis';
  static const ai = '/dashboard/ai';
  static const map = '/dashboard/map';
  static const mapNewZone = '/dashboard/map?mode=zone';
  static const drillCheck = '/dashboard/map?mode=drill';
  static const hse = '/dashboard/hse';
  static const ar = '/dashboard/ar';
  static const reports = '/dashboard/reports';
  static String zone(String siteId, String zoneId) =>
      '/dashboard/hse/zones/$zoneId?site=$siteId';
  static String newAction(String siteId, String? zoneId) =>
      '/dashboard/hse/actions/new?site=$siteId${zoneId == null ? '' : '&zone=$zoneId'}';
  static const networks = '/dashboard/map/networks';
  static String mapFor(String networkId) => '/dashboard/map?network=$networkId';
  static String newNetwork(String siteId, CoordinateSystem system) =>
      '/dashboard/map/networks/new?site=$siteId&system=${system.name}';
  static String editNetwork(String siteId, String networkId) =>
      '/dashboard/map/networks/$networkId/edit?site=$siteId';
  static String calibrateDrawing(String siteId, String drawingId) =>
      '/dashboard/map/drawings/$drawingId/calibrate?site=$siteId';

  static const _public = {splash, login, forgotPassword};
}

final routerProvider = Provider<GoRouter>((ref) {
  final auth = ref.watch(authRepositoryProvider);
  final router = GoRouter(
    initialLocation: AppRoutes.splash,
    refreshListenable: auth,
    redirect: (context, state) {
      final loggedIn = auth.currentUser != null;
      final location = state.matchedLocation;
      // The splash screen decides where to go once bootstrapping completes.
      if (location == AppRoutes.splash) return null;
      // Deep link before the session is restored: restore first, then come back.
      if (!auth.isRestored) {
        return Uri(
          path: AppRoutes.splash,
          queryParameters: {'from': state.uri.toString()},
        ).toString();
      }
      if (!loggedIn && !AppRoutes._public.contains(location)) {
        return AppRoutes.login;
      }
      if (loggedIn &&
          (location == AppRoutes.login ||
              location == AppRoutes.forgotPassword)) {
        return AppRoutes.dashboard;
      }
      // Administration is reserved to administrators (also enforced server-side).
      if (location == AppRoutes.users &&
          auth.currentUser?.role != UserRole.administrator) {
        return AppRoutes.dashboard;
      }
      if (location == AppRoutes.newSite &&
          auth.currentUser?.role != UserRole.administrator) {
        return AppRoutes.sites;
      }
      return null;
    },
    routes: [
      GoRoute(path: '/', redirect: (_, _) => AppRoutes.dashboard),
      GoRoute(
        path: AppRoutes.splash,
        builder: (_, state) =>
            SplashScreen(from: state.uri.queryParameters['from']),
      ),
      GoRoute(path: AppRoutes.login, builder: (_, _) => const LoginScreen()),
      GoRoute(
        path: AppRoutes.forgotPassword,
        builder: (_, state) => ForgotPasswordScreen(
          initialEmail: state.uri.queryParameters['email'],
        ),
      ),
      GoRoute(
        path: AppRoutes.dashboard,
        builder: (_, _) => const DashboardScreen(),
        routes: [
          // Nested so deep links keep a back stack (dashboard › settings › users).
          GoRoute(
            path: 'settings',
            builder: (_, _) => const SettingsScreen(),
            routes: [
              GoRoute(
                path: 'users',
                builder: (_, _) => const UserManagementScreen(),
              ),
            ],
          ),
          GoRoute(path: 'ai', builder: (_, _) => const AiAnalysisScreen()),
          GoRoute(path: 'ar', builder: (_, _) => const ArViewScreen()),
          GoRoute(path: 'reports', builder: (_, _) => const ReportsScreen()),
          GoRoute(
            path: 'hse',
            builder: (_, _) => const HseScreen(),
            routes: [
              GoRoute(
                path: 'zones/:zoneId',
                builder: (_, st) => ZoneDetailScreen(
                  siteId: st.uri.queryParameters['site']!,
                  zoneId: st.pathParameters['zoneId']!,
                ),
              ),
              GoRoute(
                path: 'actions/new',
                builder: (_, st) => ActionFormScreen(
                  siteId: st.uri.queryParameters['site']!,
                  zoneId: st.uri.queryParameters['zone'],
                ),
              ),
            ],
          ),
          GoRoute(
            path: 'map',
            builder: (_, st) => NetworkMapScreen(
              initialNetworkId: st.uri.queryParameters['network'],
              initialMode: st.uri.queryParameters['mode'],
            ),
            routes: [
              GoRoute(
                path: 'networks',
                builder: (_, _) => const NetworksListScreen(),
                routes: [
                  GoRoute(
                    path: 'new',
                    builder: (_, st) => NetworkFormScreen(
                      siteId: st.uri.queryParameters['site']!,
                      system: CoordinateSystem.values.firstWhere(
                        (c) => c.name == st.uri.queryParameters['system'],
                        orElse: () => CoordinateSystem.localSite,
                      ),
                    ),
                  ),
                  GoRoute(
                    path: ':networkId/edit',
                    builder: (_, st) => NetworkFormScreen(
                      siteId: st.uri.queryParameters['site']!,
                      networkId: st.pathParameters['networkId'],
                    ),
                  ),
                ],
              ),
              GoRoute(
                path: 'drawings/:drawingId/calibrate',
                builder: (_, st) => DrawingCalibrationScreen(
                  siteId: st.uri.queryParameters['site']!,
                  drawingId: st.pathParameters['drawingId']!,
                ),
              ),
            ],
          ),
          GoRoute(
            path: 'sites',
            builder: (_, _) => const SitesScreen(),
            routes: [
              GoRoute(path: 'new', builder: (_, _) => const SiteFormScreen()),
            ],
          ),
          GoRoute(
            path: 'history',
            builder: (_, _) => const HistoryScreen(),
            routes: [
              GoRoute(
                path: ':siteId/:sessionId',
                builder: (_, st) => SessionDetailScreen(
                  siteId: st.pathParameters['siteId']!,
                  sessionId: st.pathParameters['sessionId']!,
                ),
                routes: [
                  GoRoute(
                    path: 'capture',
                    builder: (_, st) => CaptureScreen(
                      siteId: st.pathParameters['siteId']!,
                      sessionId: st.pathParameters['sessionId']!,
                    ),
                  ),
                  GoRoute(
                    path: 'media/:imageId',
                    builder: (_, st) => MediaViewerScreen(
                      siteId: st.pathParameters['siteId']!,
                      sessionId: st.pathParameters['sessionId']!,
                      imageId: st.pathParameters['imageId']!,
                    ),
                    routes: [
                      GoRoute(
                        path: 'analysis',
                        builder: (_, st) => ImageAnalysisScreen(
                          siteId: st.pathParameters['siteId']!,
                          imageId: st.pathParameters['imageId']!,
                        ),
                      ),
                      GoRoute(
                        path: 'annotate',
                        builder: (_, st) => AnnotationEditorScreen(
                          siteId: st.pathParameters['siteId']!,
                          imageId: st.pathParameters['imageId']!,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
