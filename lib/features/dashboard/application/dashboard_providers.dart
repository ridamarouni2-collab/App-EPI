import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/backend/backend.dart';
import '../../../core/backend/repository_providers.dart';
import '../../../models/dashboard_snapshot.dart';
import '../../../repositories/dashboard_repository.dart';
import '../../../repositories/firestore_dashboard_repository.dart';
import '../../settings/application/settings_controller.dart';

final dashboardRepositoryProvider = Provider<DashboardRepository>((ref) =>
    ref.watch(backendProvider).isFirebase
        ? FirestoreDashboardRepository(ref.watch(firestoreProvider))
        : LocalDashboardRepository(
            sources: LocalDashboardSources(
              sites: ref.watch(sitesRepositoryProvider),
              sessions: ref.watch(scanSessionsRepositoryProvider),
              inspections: ref.watch(inspectionsRepositoryProvider),
              segments: ref.watch(pipeSegmentsRepositoryProvider),
              networks: ref.watch(pipeNetworksRepositoryProvider),
              zones: ref.watch(riskZonesRepositoryProvider),
              audit: ref.watch(inMemoryAuditStoreProvider),
            ),
          ));

final dashboardSnapshotProvider = FutureProvider<DashboardSnapshot>((ref) {
  // Demo data is only ever offered in demo mode.
  final includeDemo = !ref.watch(backendProvider).isFirebase &&
      ref.watch(settingsControllerProvider.select((s) => s.showDemoData));
  return ref
      .watch(dashboardRepositoryProvider)
      .loadSnapshot(includeDemoData: includeDemo);
});
