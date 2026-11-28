import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/audit_log.dart';
import '../models/dashboard_snapshot.dart';
import '../models/firestore_fields.dart';
import 'dashboard_repository.dart';
import 'record_repository.dart';

/// Dashboard indicators computed with Firestore aggregation queries, and the
/// activity feed read from the audit trail.
class FirestoreDashboardRepository implements DashboardRepository {
  FirestoreDashboardRepository(this._db);

  final FirebaseFirestore _db;

  Future<int> _count(Query<Map<String, dynamic>> q) async =>
      (await q.count().get()).count ?? 0;

  static ActivityType? _typeFor(String collection) => switch (collection) {
        'inspections' => ActivityType.inspection,
        'scan_sessions' || 'scan_images' => ActivityType.scanSession,
        'risk_zones' || 'corrective_actions' => ActivityType.riskZone,
        'pipe_networks' || 'pipe_segments' => ActivityType.network,
        'reports' => ActivityType.report,
        _ => null,
      };

  @override
  Future<DashboardSnapshot> loadSnapshot({required bool includeDemoData}) async {
    // Demo data is never mixed with real Firestore data.
    final results = await Future.wait([
      _count(_db.collection(Codecs.inspections.collection)),
      _count(_db.collection(Codecs.scanSessions.collection)),
      _count(_db
          .collection(Codecs.pipeSegments.collection)
          .where('verification_status', isEqualTo: 'suspected')),
      _count(_db
          .collection(Codecs.pipeNetworks.collection)
          .where('verification_status', isEqualTo: 'suspected')),
      _count(_db
          .collection(Codecs.pipeNetworks.collection)
          .where('verification_status', isEqualTo: 'physically_verified')),
      _count(_db.collection(Codecs.riskZones.collection).where('status', isEqualTo: 'open')),
    ]);

    final auditSnap = await _db
        .collection(auditCollection)
        .orderBy('at', descending: true)
        .limit(20)
        .get();
    final logs = auditSnap.docs.map((d) => AuditLog.fromMap(d.id, d.data())).toList();

    final siteNames = <String, String>{};
    final siteIds = logs.map((l) => l.siteId).where((s) => s.isNotEmpty).toSet();
    for (final id in siteIds) {
      final s = await _db.collection(Codecs.sites.collection).doc(id).get();
      siteNames[id] = Fields.string(s.data()?['name'], id);
    }

    final activities = <ActivityEntry>[
      for (final l in logs)
        if (_typeFor(l.collection) case final type?)
          ActivityEntry(
            id: l.id,
            type: type,
            reference: l.label,
            siteName: siteNames[l.siteId] ?? l.siteId,
            actorName: l.actorRole,
            timestamp: l.at ?? DateTime.now(),
          ),
    ].take(10).toList();

    return DashboardSnapshot(
      stats: DashboardStats(
        totalInspections: results[0],
        totalScanSessions: results[1],
        // Suspected networks plus suspected segments of other networks.
        suspectedLocations: results[2] + results[3],
        verifiedNetworks: results[4],
        openRiskZones: results[5],
      ),
      recentActivities: activities,
      containsDemoData: false,
    );
  }
}
