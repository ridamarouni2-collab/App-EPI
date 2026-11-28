import '../core/demo/demo_data.dart';
import '../models/audit_log.dart';
import '../models/inspection.dart';
import '../models/pipe_network.dart';
import '../models/pipe_segment.dart';
import '../models/risk_zone.dart';
import '../models/scan_session.dart';
import '../models/site.dart';
import '../models/verification_status.dart';
import 'local_record_repository.dart';
import 'record_repository.dart';
import '../models/dashboard_snapshot.dart';

/// Source of dashboard indicators.
///
/// Phase 1: no inspection data exists yet, so the local implementation
/// returns real (empty) values, optionally merged with clearly-labelled demo
/// data. Phase 2 replaces it with Firestore aggregations.
abstract class DashboardRepository {
  Future<DashboardSnapshot> loadSnapshot({required bool includeDemoData});
}

/// Demo-mode dashboard: counts the records created during this run (kept in
/// memory), or shows the fictitious, flagged demo dataset when requested.
class LocalDashboardRepository implements DashboardRepository {
  const LocalDashboardRepository({this.sources});

  final LocalDashboardSources? sources;

  @override
  Future<DashboardSnapshot> loadSnapshot({required bool includeDemoData}) async {
    if (!includeDemoData) {
      final src = sources;
      if (src == null) {
        return const DashboardSnapshot(
          stats: DashboardStats.empty,
          recentActivities: [],
          containsDemoData: false,
        );
      }
      return src.snapshot();
    }
    final now = DateTime.now();
    return DashboardSnapshot(
      stats: DemoData.stats,
      recentActivities: DemoData.activities(now),
      containsDemoData: true,
    );
  }
}

class LocalDashboardSources {
  const LocalDashboardSources({
    required this.sites,
    required this.sessions,
    required this.inspections,
    required this.segments,
    required this.networks,
    required this.zones,
    required this.audit,
  });

  final RecordRepository<Site> sites;
  final RecordRepository<ScanSession> sessions;
  final RecordRepository<Inspection> inspections;
  final RecordRepository<PipeSegment> segments;
  final RecordRepository<PipeNetwork> networks;
  final RecordRepository<RiskZone> zones;
  final InMemoryAuditStore audit;

  static ActivityType? _type(String c) => switch (c) {
        'inspections' => ActivityType.inspection,
        'scan_sessions' => ActivityType.scanSession,
        'risk_zones' || 'corrective_actions' => ActivityType.riskZone,
        'pipe_networks' || 'pipe_segments' => ActivityType.network,
        'reports' => ActivityType.report,
        _ => null,
      };

  Future<DashboardSnapshot> snapshot() async {
    final siteNames = {for (final s in await sites.watchAll().first) s.meta.id: s.name};
    final logs = [...audit.entries]..sort((a, b) => (b.at ?? DateTime(0)).compareTo(a.at ?? DateTime(0)));
    return DashboardSnapshot(
      stats: DashboardStats(
        totalInspections: (await inspections.watchAll().first).length,
        totalScanSessions: (await sessions.watchAll().first).length,
        suspectedLocations: (await segments.watchAll().first)
                .where((s) => s.verificationStatus == VerificationStatus.suspected)
                .length +
            (await networks.watchAll().first)
                .where((n) => n.verificationStatus == VerificationStatus.suspected)
                .length,
        verifiedNetworks: (await networks.watchAll().first)
            .where((n) => n.verificationStatus == VerificationStatus.physicallyVerified)
            .length,
        openRiskZones:
            (await zones.watchAll().first).where((z) => z.status == RiskZoneStatus.open).length,
      ),
      recentActivities: [
        for (final AuditLog l in logs)
          if (_type(l.collection) case final t?)
            ActivityEntry(
              id: l.id,
              type: t,
              reference: l.label,
              siteName: siteNames[l.siteId] ?? l.siteId,
              actorName: l.actorRole,
              timestamp: l.at ?? DateTime.now(),
            ),
      ].take(10).toList(),
      containsDemoData: false,
    );
  }
}
