import 'package:flutter_test/flutter_test.dart';
import 'package:underground_scan_ai/core/utils/geometry.dart';
import 'package:underground_scan_ai/features/hse_risk/application/hse_service.dart';
import 'package:underground_scan_ai/models/app_user.dart';
import 'package:underground_scan_ai/models/corrective_action.dart';
import 'package:underground_scan_ai/models/geo.dart';
import 'package:underground_scan_ai/models/pipe_enums.dart';
import 'package:underground_scan_ai/models/pipe_network.dart';
import 'package:underground_scan_ai/models/record_meta.dart';
import 'package:underground_scan_ai/models/risk_zone.dart';
import 'package:underground_scan_ai/models/verification_status.dart';
import 'package:underground_scan_ai/repositories/local_record_repository.dart';
import 'package:underground_scan_ai/repositories/record_repository.dart';

const hse = AppUser(id: 'hse-1', email: 'h@x.co', displayName: 'Leila', role: UserRole.hse);
const tech = AppUser(id: 'tech-1', email: 't@x.co', displayName: 'Omar', role: UserRole.maintenance);

HseService service(AppUser Function() user, {DateTime? now}) {
  final audit = InMemoryAuditStore();
  AuditActor? actor() => AuditActor(uid: user().id, role: user().role.name);
  return HseService(
    InMemoryRecordRepository<RiskZone>(Codecs.riskZones, actor, audit),
    InMemoryRecordRepository<CorrectiveAction>(Codecs.correctiveActions, actor, audit),
    user,
    clock: () => now ?? DateTime(2026, 11, 28, 10),
  );
}

PipeNetwork net(String id, List<RoutePoint> route, {VerificationStatus status = VerificationStatus.suspected}) =>
    PipeNetwork(
      meta: RecordMeta(id: id, siteId: 's'),
      pipeId: id,
      material: PipeMaterial.pehd,
      sourceType: SourceType.visualObservation,
      verificationStatus: status,
      routeCoordinates: route,
    );

void main() {
  group('geometry', () {
    test('point in polygon', () {
      const sq = [RoutePoint(0, 0), RoutePoint(4, 0), RoutePoint(4, 4), RoutePoint(0, 4)];
      expect(pointInPolygon(const RoutePoint(2, 2), sq), isTrue);
      expect(pointInPolygon(const RoutePoint(5, 2), sq), isFalse);
      const l = [RoutePoint(0, 0), RoutePoint(6, 0), RoutePoint(6, 2), RoutePoint(2, 2), RoutePoint(2, 6), RoutePoint(0, 6)];
      expect(pointInPolygon(const RoutePoint(4, 4), l), isFalse, reason: 'concave notch');
      expect(pointInPolygon(const RoutePoint(1, 5), l), isTrue);
    });

    test('distance to polyline', () {
      const line = [RoutePoint(0, 0), RoutePoint(10, 0), RoutePoint(10, 10)];
      expect(distanceToPolyline(const RoutePoint(5, 1.2), line), closeTo(1.2, 1e-9));
      expect(distanceToPolyline(const RoutePoint(11, 5), line), closeTo(1, 1e-9));
    });
  });

  group('drilling check', () {
    final corridor = const RiskZone(
      meta: RecordMeta(id: 'z1', siteId: 's'),
      code: 'NP-1', name: 'c', zoneType: RiskZoneType.drillingProhibited, riskLevel: RiskLevel.critical,
      geometry: ZoneGeometry.corridor, corridorRoute: [RoutePoint(0, 0), RoutePoint(10, 0)], bufferMeters: 1.5,
    );

    test('inside a corridor = prohibited; the boundary is included', () {
      final r = HseService.check(const RoutePoint(5, 1.5), [corridor], const []);
      expect(r.prohibited, isTrue);
      expect(r.zones.single.code, 'NP-1');
      expect(HseService.check(const RoutePoint(5, 1.6), [corridor], const []).zones, isEmpty);
    });

    test('closed zones and rejected routes do not count; nearby routes warn', () {
      final closed = corridor.copyWith(status: RiskZoneStatus.closed);
      final suspected = net('EF-01', const [RoutePoint(0, 5), RoutePoint(10, 5)]);
      final rejected = net('EF-02', const [RoutePoint(0, 4), RoutePoint(10, 4)], status: VerificationStatus.rejected);
      final r = HseService.check(const RoutePoint(5, 3.5), [closed], [suspected, rejected]);
      expect(r.zones, isEmpty);
      expect(r.nearbyNetworks.single.$1.pipeId, 'EF-01');
      expect(r.nearbyNetworks.single.$2, closeTo(1.5, 1e-9));
      expect(r.hasWarning, isTrue);
      expect(r.prohibited, isFalse);
      expect(HseService.check(const RoutePoint(5, 2.9), const [], [suspected]).hasWarning, isFalse,
          reason: '2.1 m > 2 m threshold');
    });
  });

  group('HseService', () {
    test('corridor zone from a network freezes its route and buffer', () async {
      final s = service(() => hse);
      final z = await s.createCorridorZone(
          network: net('EF-01', const [RoutePoint(0, 0), RoutePoint(8, 0)]),
          code: ' NP-EF-01 ', name: 'Interdiction', level: RiskLevel.critical, bufferMeters: 1.5);
      expect(z.code, 'NP-EF-01');
      expect(z.geometry, ZoneGeometry.corridor);
      expect(z.drillingProhibited, isTrue);
      expect(z.relatedNetworkIds, ['EF-01']);
      expect(z.corridorRoute, hasLength(2));
      expect(() => s.createCorridorZone(network: net('x', const [RoutePoint(0, 0), RoutePoint(1, 0)]),
          code: 'a', name: 'b', level: RiskLevel.low, bufferMeters: 25), throwsA(isA<RecordValidationException>()));
    });

    test('polygon zones need 3 points; the inspection log appends with author', () async {
      final s = service(() => hse);
      expect(() => s.createPolygonZone(siteId: 's', code: 'RZ', name: 'n', type: RiskZoneType.undergroundUtility,
          level: RiskLevel.high, polygon: const [RoutePoint(0, 0), RoutePoint(1, 1)]), throwsA(isA<RecordValidationException>()));
      var z = await s.createPolygonZone(siteId: 's', code: 'RZ', name: 'n', type: RiskZoneType.undergroundUtility,
          level: RiskLevel.high, polygon: const [RoutePoint(0, 0), RoutePoint(3, 0), RoutePoint(3, 3)]);
      z = await s.addComment(z, ' Zone balisée et photographiée ');
      z = await s.addComment(z, 'Contrôle hebdomadaire OK');
      expect(z.journal.map((c) => c.text), ['Zone balisée et photographiée', 'Contrôle hebdomadaire OK']);
      expect(z.journal.first.byName, 'Leila');
      final back = RiskZone.fromMap(z.meta.id, {...z.toFields(), 'site_id': 's'});
      expect(back.journal, hasLength(2));
      z = await s.setZoneStatus(z, RiskZoneStatus.closed);
      expect(z.isOpen, isFalse);
    });

    test('action workflow: responsible progresses, HSE validates and signs', () async {
      var current = hse;
      final s = service(() => current);
      var a = await s.createAction(siteId: 's', title: 'Marquer la zone', responsibleName: 'Omar',
          responsibleUid: 'tech-1', deadline: DateTime(2026, 12, 5), riskZoneId: 'z1');
      expect(HseService.canProgress(tech, a), isTrue);
      expect(HseService.canManage(tech), isFalse);
      current = tech;
      a = await s.setActionStatus(a, ActionStatus.inProgress);
      a = await s.setActionStatus(a, ActionStatus.done);
      current = hse;
      a = await s.setActionStatus(a, ActionStatus.validated, comment: 'Marquage vérifié');
      expect(a.status, ActionStatus.validated);
      expect(a.validatedBy, 'hse-1');
      expect(a.validationComment, 'Marquage vérifié');
    });

    test('overdue only for unfinished actions past their deadline', () {
      CorrectiveAction a(ActionStatus st, DateTime d) => CorrectiveAction(
          meta: const RecordMeta.draft('s'), title: 't', responsibleName: 'r', deadline: d, status: st);
      final now = DateTime(2026, 11, 28, 15);
      expect(HseService.isOverdue(a(ActionStatus.open, DateTime(2026, 11, 27)), now), isTrue);
      expect(HseService.isOverdue(a(ActionStatus.inProgress, DateTime(2026, 11, 28)), now), isFalse, reason: 'due today');
      expect(HseService.isOverdue(a(ActionStatus.done, DateTime(2026, 11, 1)), now), isFalse);
    });
  });
}
