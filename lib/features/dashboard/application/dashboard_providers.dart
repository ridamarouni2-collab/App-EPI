import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/backend/backend.dart';
import '../../../models/dashboard_snapshot.dart';
import '../../../repositories/dashboard_repository.dart';
import '../../../repositories/firestore_dashboard_repository.dart';
import '../../settings/application/settings_controller.dart';

final dashboardRepositoryProvider = Provider<DashboardRepository>((ref) =>
    ref.watch(backendProvider).isFirebase
        ? FirestoreDashboardRepository(ref.watch(firestoreProvider))
        : const LocalDashboardRepository());

final dashboardSnapshotProvider = FutureProvider<DashboardSnapshot>((ref) {
  // Demo data is only ever offered in demo mode.
  final includeDemo = !ref.watch(backendProvider).isFirebase &&
      ref.watch(settingsControllerProvider.select((s) => s.showDemoData));
  return ref
      .watch(dashboardRepositoryProvider)
      .loadSnapshot(includeDemoData: includeDemo);
});
