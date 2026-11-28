import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:underground_scan_ai/models/corrective_action.dart';
import 'package:underground_scan_ai/models/firestore_fields.dart';
import 'package:underground_scan_ai/models/geo.dart';
import 'package:underground_scan_ai/models/inspection.dart';
import 'package:underground_scan_ai/models/pipe_enums.dart';
import 'package:underground_scan_ai/models/pipe_network.dart';
import 'package:underground_scan_ai/models/pipe_segment.dart';
import 'package:underground_scan_ai/models/record_meta.dart';
import 'package:underground_scan_ai/models/report.dart';
import 'package:underground_scan_ai/models/risk_zone.dart';
import 'package:underground_scan_ai/models/scan_image.dart';
import 'package:underground_scan_ai/models/scan_session.dart';
import 'package:underground_scan_ai/models/site.dart';
import 'package:underground_scan_ai/models/verification_status.dart';

const _meta = RecordMeta.draft('site-1');

PipeNetwork net({
  SourceType source = SourceType.visualObservation,
  VerificationStatus status = VerificationStatus.suspected,
  double? depth,
  String? depthRef,
}) =>
    PipeNetwork(
      meta: _meta,
      pipeId: 'EF-01',
      material: PipeMaterial.pehd,
      diameterMm: 63,
      sourceType: source,
      verificationStatus: status,
      knownDepthMeters: depth,
      depthReference: depthRef,
      routeCoordinates: const [RoutePoint(0, 0), RoutePoint(4.5, 2)],
    );

/// Encodes like Firestore would store it, then decodes.
T roundTrip<T extends SiteRecord>(T r, T Function(String, Map<String, Object?>) fromMap) =>
    fromMap('id-1', {...r.toFields(), 'site_id': 'site-1'});

void main() {
  test('enum wire format is snake_case', () {
    expect(Fields.enumWire(SourceType.aiHypothesis), 'ai_hypothesis');
    expect(Fields.enumWire(VerificationStatus.physicallyVerified), 'physically_verified');
    expect(Fields.enumWire(RiskZoneType.drillingProhibited), 'drilling_prohibited');
    expect(Fields.enumFrom(SourceType.values, 'gpr_survey', SourceType.aiHypothesis), SourceType.gprSurvey);
    expect(Fields.enumFrom(SourceType.values, 'garbage', SourceType.aiHypothesis), SourceType.aiHypothesis);
  });

  test('every model survives a Firestore round trip', () {
    final now = DateTime.utc(2026, 11, 28, 10, 30);
    final n = roundTrip(net(source: SourceType.engineeringDrawing, status: VerificationStatus.documented, depth: 0.9, depthRef: 'DWG-12'), PipeNetwork.fromMap);
    expect(n.pipeId, 'EF-01');
    expect(n.material, PipeMaterial.pehd);
    expect(n.knownDepthMeters, 0.9);
    expect(n.sourceType, SourceType.engineeringDrawing);
    expect(n.verificationStatus, VerificationStatus.documented);
    expect(n.routeCoordinates, const [RoutePoint(0, 0), RoutePoint(4.5, 2)]);
    expect(n.meta.siteId, 'site-1');

    final s = roundTrip(
        ScanSession(meta: _meta, reference: 'S-1', inspectorId: 'u', startedAt: now,
            position: const GeoPosition(latitude: 33.5, longitude: -7.6, accuracyMeters: 12)),
        ScanSession.fromMap);
    expect(s.startedAt.isAtSameMomentAs(now), isTrue);
    expect(s.position?.accuracyMeters, 12);

    final img = roundTrip(
        ScanImage(meta: _meta, sessionId: 's', storagePath: 'p', contentType: 'image/jpeg',
            sizeBytes: 3, sha256: 'a' * 64, capturedAt: now),
        ScanImage.fromMap);
    expect(img.sha256, 'a' * 64);
    expect(img.toFields()['captured_at'], isA<Timestamp>());

    final seg = roundTrip(
        const PipeSegment(meta: _meta, networkId: 'n', startPoint: RoutePoint(0, 0),
            endPoint: RoutePoint(1, 1), material: PipeMaterial.ppr,
            sourceType: SourceType.fieldVerification,
            verificationStatus: VerificationStatus.physicallyVerified),
        PipeSegment.fromMap);
    expect(seg.endPoint, const RoutePoint(1, 1));

    final z = roundTrip(
        const RiskZone(meta: _meta, code: 'RZ', name: 'Zone', zoneType: RiskZoneType.drillingProhibited,
            riskLevel: RiskLevel.critical),
        RiskZone.fromMap);
    expect(z.riskLevel, RiskLevel.critical);
    expect(z.drillingProhibited, isTrue);

    expect(roundTrip(Inspection(meta: _meta, reference: 'I', inspectorId: 'u', inspectionDate: now,
        status: InspectionStatus.inProgress), Inspection.fromMap).status, InspectionStatus.inProgress);
    expect(roundTrip(CorrectiveAction(meta: _meta, title: 'T', responsibleName: 'R', deadline: now,
        status: ActionStatus.inProgress), CorrectiveAction.fromMap).status, ActionStatus.inProgress);
    expect(roundTrip(const Report(meta: _meta, reference: 'R', inspectionId: 'i', storagePath: 'p', sha256: 'x'),
        Report.fromMap).reference, 'R');
    expect(roundTrip(const Site(meta: RecordMeta.draft(''), name: 'Usine', companyName: 'ACME'),
        Site.fromMap).companyName, 'ACME');
  });

  group('evidence rules (never invent depth, AI is a hypothesis)', () {
    test('depth requires a validated source and a reference', () {
      expect(net(depth: 1.2, depthRef: 'x').validate(), contains('depth_requires_validated_source'));
      expect(net(source: SourceType.aiHypothesis, depth: 1.2, depthRef: 'x').validate(),
          contains('depth_requires_validated_source'));
      expect(net(source: SourceType.engineeringDrawing, status: VerificationStatus.documented, depth: 1.2)
          .validate(), contains('depth_reference_required'));
      expect(net(source: SourceType.gprSurvey, depth: 1.2, depthRef: 'GPR-7').validate(), isEmpty);
    });

    test('an AI hypothesis cannot be documented or verified', () {
      for (final s in [VerificationStatus.documented, VerificationStatus.physicallyVerified]) {
        expect(net(source: SourceType.aiHypothesis, status: s).validate(),
            contains('ai_hypothesis_cannot_be_confirmed'));
      }
      expect(net(source: SourceType.aiHypothesis, status: VerificationStatus.rejected).validate(), isEmpty);
    });

    test('other invariants', () {
      expect(const RiskZone(meta: _meta, code: 'R', name: 'n', zoneType: RiskZoneType.drillingProhibited,
          riskLevel: RiskLevel.high, drillingProhibited: false).validate(),
          contains('drilling_zone_must_prohibit_drilling'));
      expect(CorrectiveAction(meta: _meta, title: 'T', responsibleName: 'R', deadline: DateTime(2027),
          status: ActionStatus.validated).validate(), contains('validation_requires_validator'));
      expect(ScanImage(meta: _meta, sessionId: 's', storagePath: 'p', contentType: 'video/mp4',
          sizeBytes: 1, sha256: 'a' * 64, capturedAt: DateTime(2026)).validate(),
          contains('content_type_mismatch'));
    });
  });
}
