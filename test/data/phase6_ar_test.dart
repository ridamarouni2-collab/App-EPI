import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:underground_scan_ai/core/ar/ar_scene.dart';
import 'package:underground_scan_ai/core/ar/ar_session.dart';
import 'package:underground_scan_ai/models/map_reference.dart';
import 'package:underground_scan_ai/models/geo.dart';
import 'package:underground_scan_ai/models/pipe_enums.dart';
import 'package:underground_scan_ai/models/pipe_network.dart';
import 'package:underground_scan_ai/models/record_meta.dart';
import 'package:underground_scan_ai/models/risk_zone.dart';
import 'package:underground_scan_ai/models/verification_status.dart';
import 'package:vector_math/vector_math_64.dart';

/// Simulates the phone: AR world = local rotated by [deg], shifted, floor at y = -1.2.
Vector3 world(RoutePoint p, {double deg = 30, double tx = 2, double tz = -3}) {
  final a = deg * math.pi / 180;
  final x = p.x * math.cos(a) - p.y * math.sin(a) + tx;
  final north = p.x * math.sin(a) + p.y * math.cos(a);
  return Vector3(x, -1.2, -north + tz);
}

void expectClose(Vector3 a, Vector3 b, [double tol = 1e-6]) {
  expect((a - b).length, lessThan(tol), reason: '$a vs $b');
}

PipeNetwork net(List<RoutePoint> route, {VerificationStatus s = VerificationStatus.suspected}) => PipeNetwork(
      meta: const RecordMeta(id: 'n1', siteId: 's'),
      pipeId: 'EF-01',
      material: PipeMaterial.pehd,
      sourceType: SourceType.visualObservation,
      verificationStatus: s,
      routeCoordinates: route,
    );

void main() {
  group('ArAlignment', () {
    test('two anchors align exactly (rotation, translation, floor height)', () {
      const a = RoutePoint(0, 0), b = RoutePoint(10, 0);
      final al = ArAlignment.solve([ArAnchorPair(a, world(a)), ArAnchorPair(b, world(b))]);
      expect(al.scale, closeTo(1, 1e-9));
      expect(al.rmsErrorMeters, lessThan(1e-9));
      for (final p in const [RoutePoint(3, 4), RoutePoint(-7, 12.5)]) {
        expectClose(al.toWorld(p), world(p));
      }
    });

    test('handedness: map east/north stay east/north on the floor', () {
      const a = RoutePoint(0, 0), b = RoutePoint(0, 10);
      final al = ArAlignment.solve([ArAnchorPair(a, world(a, deg: 0)), ArAnchorPair(b, world(b, deg: 0))]);
      final east = al.toWorld(const RoutePoint(5, 0));
      expect(east.x, closeTo(world(const RoutePoint(5, 0), deg: 0).x, 1e-9), reason: 'not mirrored');
    });

    test('least squares with noisy taps reports a realistic error; inverse round-trips', () {
      final rnd = math.Random(4);
      Vector3 noisy(RoutePoint p) => world(p) + Vector3(rnd.nextDouble() * 0.1 - 0.05, 0, rnd.nextDouble() * 0.1 - 0.05);
      const pts = [RoutePoint(0, 0), RoutePoint(12, 0), RoutePoint(12, 8), RoutePoint(0, 8)];
      final al = ArAlignment.solve([for (final p in pts) ArAnchorPair(p, noisy(p))]);
      expect(al.anchorCount, 4);
      expect(al.rmsErrorMeters, inExclusiveRange(0.001, 0.06));
      expect(al.scale, closeTo(1, 0.01));
      final back = al.toLocal(al.toWorld(const RoutePoint(5.5, -2)));
      expect(back.x, closeTo(5.5, 1e-9));
      expect(back.y, closeTo(-2, 1e-9));
    });

    test('degenerate anchors are refused', () {
      expect(() => ArAlignment.solve([ArAnchorPair(const RoutePoint(0, 0), Vector3.zero())]), throwsArgumentError);
      expect(
          () => ArAlignment.solve([
                ArAnchorPair(const RoutePoint(1, 1), Vector3.zero()),
                ArAnchorPair(const RoutePoint(1, 1), Vector3(1, 0, 0)),
              ]),
          throwsArgumentError);
    });
  });

  test('tube transform puts a +Y cylinder exactly between its two points', () {
    final t = ArTube(kind: ArOverlayKind.estimated, from: Vector3(1, 0, 2), to: Vector3(4, 0, -2), radius: 0.03);
    expect(t.length, closeTo(5, 1e-9));
    final m = t.transform;
    expectClose(m.transformed3(Vector3(0, 2.5, 0)), t.to);
    expectClose(m.transformed3(Vector3(0, -2.5, 0)), t.from);
  });

  group('buildArScene', () {
    final al = ArAlignment.solve([
      ArAnchorPair(const RoutePoint(0, 0), world(const RoutePoint(0, 0))),
      ArAnchorPair(const RoutePoint(10, 0), world(const RoutePoint(10, 0))),
    ]);

    test('runs use their own evidence; rejected runs are hidden; overlays float above the floor', () {
      final n = net(const [RoutePoint(0, 0), RoutePoint(4, 0), RoutePoint(4, 4), RoutePoint(8, 4)]);
      final scene = buildArScene(alignment: al, networks: [n], zones: const [], runStatuses: {
        'n1': [VerificationStatus.suspected, VerificationStatus.physicallyVerified, VerificationStatus.rejected],
      });
      expect(scene.tubes.map((t) => t.kind), [ArOverlayKind.estimated, ArOverlayKind.verified]);
      expect(scene.tubes.first.label, 'EF-01');
      expect(scene.tubes.first.from.y, closeTo(-1.2 + 0.02, 1e-9));
    });

    test('documented route is blue; zones are red (polygon closed, corridor = two edges)', () {
      final doc = net(const [RoutePoint(0, 0), RoutePoint(5, 0)], s: VerificationStatus.documented);
      const poly = RiskZone(
        meta: RecordMeta(id: 'z1', siteId: 's'), code: 'RZ', name: 'n', zoneType: RiskZoneType.drillingProhibited,
        riskLevel: RiskLevel.high, polygon: [RoutePoint(0, 0), RoutePoint(2, 0), RoutePoint(2, 2)]);
      const corridor = RiskZone(
        meta: RecordMeta(id: 'z2', siteId: 's'), code: 'NP', name: 'n', zoneType: RiskZoneType.drillingProhibited,
        riskLevel: RiskLevel.critical, geometry: ZoneGeometry.corridor,
        corridorRoute: [RoutePoint(0, 0), RoutePoint(10, 0)], bufferMeters: 1.5);
      final closed = poly.copyWith(status: RiskZoneStatus.closed);
      final scene = buildArScene(alignment: al, networks: [doc], zones: [poly, corridor, closed], runStatuses: const {});
      expect(scene.tubes.where((t) => t.kind == ArOverlayKind.documented), hasLength(1));
      final risk = scene.tubes.where((t) => t.kind == ArOverlayKind.risk).toList();
      expect(risk, hasLength(3 + 2), reason: 'triangle closed + 2 corridor edges; closed zone hidden');
      final edges = risk.skip(3).toList();
      final mid0 = al.toLocal((edges[0].from + edges[0].to) * 0.5);
      final mid1 = al.toLocal((edges[1].from + edges[1].to) * 0.5);
      expect((mid0.y - mid1.y).abs(), closeTo(3, 1e-6), reason: '±1.5 m');
    });
  });

  group('ArSession', () {
    test('needs two references, aligns in order, then solves automatically', () {
      final s = ArSession();
      final c4 = refAt('C4', 0, 0), c9 = refAt('C9', 10, 0), wall = refAt('Mur', 10, 8);
      s.toggle(c4);
      expect(s.canStartAlignment, isFalse);
      expect(() => s.startAlignment(), throwsStateError);
      s
        ..toggle(c9)
        ..toggle(wall)
        ..startAlignment();
      expect(s.step, ArStep.align);
      expect(s.nextReference, c4);
      s.onFloorTap(world(c4.point));
      s.onFloorTap(Vector3(99, 0, 99)); // wrong tap
      s.undoAnchor();
      expect(s.nextReference, c9);
      s.onFloorTap(world(c9.point));
      expect(s.step, ArStep.align, reason: 'third reference still to tap');
      s.onFloorTap(world(wall.point));
      expect(s.step, ArStep.view);
      expect(s.alignment!.rmsErrorMeters, lessThan(1e-6));
      expect(s.isReliable, isTrue);
    });

    test('markers placed in AR come back as local coordinates', () {
      final s = ArSession()
        ..toggle(refAt('A', 0, 0))
        ..toggle(refAt('B', 12, 0))
        ..startAlignment();
      s.onFloorTap(world(const RoutePoint(0, 0)));
      s.onFloorTap(world(const RoutePoint(12, 0)));
      expect(s.onFloorTap(world(const RoutePoint(3, 3))), isNull, reason: 'view mode ignores taps');
      s.startMarker();
      final p = s.onFloorTap(world(const RoutePoint(4.2, -1.5)))!;
      expect(p.x, closeTo(4.2, 1e-9));
      expect(p.y, closeTo(-1.5, 1e-9));
      expect(s.step, ArStep.view);
    });

    test('a bad alignment is flagged unreliable', () {
      final s = ArSession()
        ..toggle(refAt('A', 0, 0))
        ..toggle(refAt('B', 10, 0))
        ..toggle(refAt('C', 0, 10))
        ..startAlignment();
      s.onFloorTap(world(const RoutePoint(0, 0)));
      s.onFloorTap(world(const RoutePoint(10, 0)));
      s.onFloorTap(world(const RoutePoint(0, 10)) + Vector3(1.5, 0, 0)); // tapped 1.5 m off
      expect(s.isReliable, isFalse);
    });
  });
}


// ---------- ArSession helpers ----------
MapReference refAt(String name, double x, double y) =>
    MapReference(meta: RecordMeta(id: name, siteId: 's'), name: name, point: RoutePoint(x, y));
