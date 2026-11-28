import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:underground_scan_ai/core/utils/geometry.dart';
import 'package:underground_scan_ai/features/network_map/application/network_service.dart';
import 'package:underground_scan_ai/features/network_map/presentation/local_map_view.dart';
import 'package:underground_scan_ai/models/geo.dart';
import 'package:underground_scan_ai/models/map_reference.dart';
import 'package:underground_scan_ai/models/pipe_enums.dart';
import 'package:underground_scan_ai/models/pipe_network.dart';
import 'package:underground_scan_ai/models/pipe_segment.dart';
import 'package:underground_scan_ai/models/record_meta.dart';
import 'package:underground_scan_ai/models/site_drawing.dart';
import 'package:underground_scan_ai/models/verification_status.dart';
import 'package:underground_scan_ai/repositories/local_record_repository.dart';
import 'package:underground_scan_ai/repositories/media_storage_repository.dart';
import 'package:underground_scan_ai/repositories/record_repository.dart';

const actor = AuditActor(uid: 'm-1', role: 'maintenance');

NetworkService makeService({InMemoryMediaStorageRepository? storage}) {
  final audit = InMemoryAuditStore();
  return NetworkService(
    networks: InMemoryRecordRepository<PipeNetwork>(Codecs.pipeNetworks, () => actor, audit),
    segments: InMemoryRecordRepository<PipeSegment>(Codecs.pipeSegments, () => actor, audit),
    references: InMemoryRecordRepository<MapReference>(Codecs.mapReferences, () => actor, audit),
    drawings: InMemoryRecordRepository<SiteDrawing>(Codecs.siteDrawings, () => actor, audit),
    storage: storage ?? InMemoryMediaStorageRepository(),
    actor: () => actor,
  );
}

PipeNetwork draft({List<RoutePoint> route = const []}) => PipeNetwork(
      meta: const RecordMeta.draft('site-1'),
      pipeId: 'EF-PEHD-02',
      material: PipeMaterial.pehd,
      diameterMm: 63,
      sourceType: SourceType.visualObservation,
      verificationStatus: VerificationStatus.suspected,
      routeCoordinates: route,
      startLabel: 'Vanne V12',
      endLabel: 'Regard R3',
    );

void main() {
  group('geometry', () {
    test('route length in local metres and in WGS84', () {
      expect(routeLengthMeters(const [RoutePoint(0, 0), RoutePoint(3, 4), RoutePoint(3, 10)], CoordinateSystem.localSite), 11);
      // 0.001° of latitude ≈ 111.2 m
      expect(routeLengthMeters(const [RoutePoint(-7.6, 33.5), RoutePoint(-7.6, 33.501)], CoordinateSystem.wgs84),
          closeTo(111.2, 0.5));
    });

    test('distance to segment', () {
      expect(distanceToSegment(5, 3, 0, 0, 10, 0), 3);
      expect(distanceToSegment(-4, 3, 0, 0, 10, 0), 5);
    });

    test('drawing calibration: scale, rotation and y-axis flip', () {
      // 20 px per metre, drawing aligned with the grid, pixel (100, 500) is local (0, 0).
      const c = DrawingCalibration(
        imageA: RoutePoint(100, 500), localA: RoutePoint(0, 0),
        imageB: RoutePoint(300, 500), localB: RoutePoint(10, 0),
      );
      final t = DrawingTransform.fromCalibration(c);
      expect(t.scale, closeTo(0.05, 1e-9));
      expect(t.rotationDeg, closeTo(0, 1e-9));
      final p = t.toLocal(100, 300); // 200 px *up* in the image
      expect(p.x, closeTo(0, 1e-9));
      expect(p.y, closeTo(10, 1e-9), reason: 'image y goes down, local y goes up');
    });

    test('rotated drawing maps both calibration points exactly', () {
      const c = DrawingCalibration(
        imageA: RoutePoint(50, 60), localA: RoutePoint(12, -3),
        imageB: RoutePoint(410, 220), localB: RoutePoint(18.5, 7.25),
      );
      final t = DrawingTransform.fromCalibration(c);
      for (final (img, loc) in [(c.imageA, c.localA), (c.imageB, c.localB)]) {
        final p = t.toLocal(img.x, img.y);
        expect(p.x, closeTo(loc.x, 1e-9));
        expect(p.y, closeTo(loc.y, 1e-9));
      }
      expect(() => DrawingTransform.fromCalibration(DrawingCalibration(
          imageA: c.imageA, localA: c.localA, imageB: c.imageA, localB: c.localB)), throwsArgumentError);
    });

    test('canvas matrix places drawing pixels exactly where the frame puts their local point', () {
      const c = DrawingCalibration(
        imageA: RoutePoint(50, 60), localA: RoutePoint(12, -3),
        imageB: RoutePoint(410, 220), localB: RoutePoint(18.5, 7.25),
      );
      final t = DrawingTransform.fromCalibration(c);
      final frame = MapFrame.around(const [RoutePoint(-10, -10), RoutePoint(40, 30)]);
      final m = Matrix4.fromFloat64List(drawingMatrix(frame, t));
      for (final (px, py) in [(0.0, 0.0), (50.0, 60.0), (800.0, 30.0), (123.0, 456.0)]) {
        final viaMatrix = MatrixUtils.transformPoint(m, Offset(px, py));
        final expected = frame.toCanvas(t.toLocal(px, py));
        expect((viaMatrix - expected).distance, lessThan(1e-6));
      }
    });

    test('map frame round-trips and always contains the origin', () {
      final f = MapFrame.around(const [RoutePoint(40, 50)]);
      expect(f.minX, lessThanOrEqualTo(0));
      expect(f.minY, lessThanOrEqualTo(0));
      final back = f.toLocal(f.toCanvas(const RoutePoint(12.3, -4.5)));
      expect(back.x, closeTo(12.3, 1e-9));
      expect(back.y, closeTo(-4.5, 1e-9));
    });

    test('hit test finds the nearest run of a route', () {
      final f = MapFrame.around(const []);
      final n = draft(route: const [RoutePoint(0, 0), RoutePoint(10, 0), RoutePoint(10, 10)])
          .copyWith(meta: const RecordMeta(id: 'n1', siteId: 'site-1'));
      final near = f.toCanvas(const RoutePoint(10.1, 5));
      expect(hitTestNetworks(f, [n], near, 12), ('n1', 1));
      expect(hitTestNetworks(f, [n], f.toCanvas(const RoutePoint(5, 5)), 12), isNull);
    });
  });

  group('NetworkService', () {
    test('network fields round-trip and a 1-point route is invalid', () {
      final n = draft(route: const [RoutePoint(1, 2), RoutePoint(3, 4)]);
      final back = PipeNetwork.fromMap('x', {...n.toFields(), 'site_id': 'site-1'});
      expect(back.startLabel, 'Vanne V12');
      expect(back.endLabel, 'Regard R3');
      expect(back.routeCoordinates, n.routeCoordinates);
      expect(draft(route: const [RoutePoint(1, 1)]).validate(), contains('route_needs_2_points'));
    });

    test('segments inherit the network evidence until one is documented', () async {
      final s = makeService();
      var n = await s.create(draft());
      n = await s.saveRoute(n, const [RoutePoint(0, 0), RoutePoint(5, 0), RoutePoint(5, 8)]);
      var segs = await s.segments.watchAll().first;
      var ev = NetworkService.evidence(n, segs);
      expect(ev.map((e) => e.status), [VerificationStatus.suspected, VerificationStatus.suspected]);
      expect(ev.every((e) => e.record == null), isTrue);

      // A trench opened on run 2 proves it physically, with measured depth.
      final seg = await s.setSegmentEvidence(n, 1,
          sourceType: SourceType.fieldVerification,
          status: VerificationStatus.physicallyVerified,
          knownDepthMeters: 0.65,
          depthReference: 'Fouille F-07');
      expect(seg.startPoint, const RoutePoint(5, 0));
      segs = await s.segments.watchAll().first;
      ev = NetworkService.evidence(n, segs);
      expect(ev[0].status, VerificationStatus.suspected);
      expect(ev[1].status, VerificationStatus.physicallyVerified);
      expect(ev[1].record?.knownDepthMeters, 0.65);

      // Updating reuses the same record.
      await s.setSegmentEvidence(n, 1,
          existing: ev[1].record,
          sourceType: SourceType.fieldVerification,
          status: VerificationStatus.physicallyVerified,
          knownDepthMeters: 0.7,
          depthReference: 'Fouille F-07');
      expect(await s.segments.watchAll().first, hasLength(1));

      // Redrawing the route detaches the documented segment (not lost).
      n = await s.saveRoute(n, const [RoutePoint(0, 0), RoutePoint(6, 0), RoutePoint(6, 8)]);
      segs = await s.segments.watchAll().first;
      expect(NetworkService.detached(n, segs), hasLength(1));
      expect(NetworkService.evidence(n, segs).every((e) => e.record == null), isTrue);
    });

    test('a segment cannot get a depth without a validated source', () async {
      final s = makeService();
      var n = await s.create(draft());
      n = await s.saveRoute(n, const [RoutePoint(0, 0), RoutePoint(5, 0)]);
      expect(
        () => s.setSegmentEvidence(n, 0,
            sourceType: SourceType.visualObservation, status: VerificationStatus.suspected,
            knownDepthMeters: 1.2, depthReference: 'estimation'),
        throwsA(isA<RecordValidationException>()),
      );
      expect(() => s.setSegmentEvidence(n, 3, sourceType: SourceType.gprSurvey, status: VerificationStatus.documented),
          throwsRangeError);
    });

    test('drawing import reads the real size, stores the file and calibrates', () async {
      final storage = InMemoryMediaStorageRepository();
      final s = makeService(storage: storage);
      final png = Uint8List.fromList(img.encodePng(img.Image(width: 640, height: 480)));
      final d = await s.importDrawing(
          siteId: 'site-1', bytes: png, contentType: 'image/png', name: 'Plan RDC', drawingNumber: ' P-104 ');
      expect(d.widthPx, 640);
      expect(d.heightPx, 480);
      expect(d.drawingNumber, 'P-104');
      expect(d.isCalibrated, isFalse);
      expect(storage.objects.keys.single, startsWith('sites/site-1/drawings/'));
      expect(d.sha256, sha256Hex(png));

      final cal = await s.calibrate(d, const DrawingCalibration(
          imageA: RoutePoint(0, 480), localA: RoutePoint(0, 0), imageB: RoutePoint(640, 480), localB: RoutePoint(32, 0)));
      expect(cal.isCalibrated, isTrue);
      expect(DrawingTransform.fromCalibration(cal.calibration!).scale, closeTo(0.05, 1e-9));
    });

    test('non-image drawings are rejected and nothing is stored', () async {
      final storage = InMemoryMediaStorageRepository();
      final s = makeService(storage: storage);
      await expectLater(
        s.importDrawing(siteId: 'site-1', bytes: Uint8List.fromList('%PDF-1.7'.codeUnits), contentType: 'application/pdf', name: 'x'),
        throwsA(isA<MediaRejectedException>()),
      );
      expect(storage.objects, isEmpty);
    });

    test('reference points', () async {
      final r = await makeService().addReference('site-1', ' Poteau C4 ', const RoutePoint(12.5, 8), description: '  ');
      expect(r.name, 'Poteau C4');
      expect(r.description, isNull);
      expect(r.point, const RoutePoint(12.5, 8));
    });
  });

  test('earth radius sanity for haversine', () {
    expect(haversineMeters(0, 0, 0, 1), closeTo(2 * math.pi * 6371000 / 360, 1));
  });
}
