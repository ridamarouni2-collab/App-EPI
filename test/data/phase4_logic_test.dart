import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:underground_scan_ai/core/vision/surface_cv_analyzer.dart';
import 'package:underground_scan_ai/features/ai_analysis/application/analysis_service.dart';
import 'package:underground_scan_ai/models/ai_observation.dart';
import 'package:underground_scan_ai/models/app_user.dart';
import 'package:underground_scan_ai/models/geo.dart';
import 'package:underground_scan_ai/models/pipe_enums.dart';
import 'package:underground_scan_ai/models/record_meta.dart';
import 'package:underground_scan_ai/models/scan_image.dart';
import 'package:underground_scan_ai/models/verification_status.dart';
import 'package:underground_scan_ai/repositories/local_record_repository.dart';
import 'package:underground_scan_ai/repositories/record_repository.dart';

import '../vision/surface_cv_analyzer_test.dart' show concrete;

const hse = AppUser(id: 'hse-1', email: 'h@x.co', displayName: 'HSE', role: UserRole.hse);
final photo = ScanImage(
  meta: const RecordMeta(id: 'img-1', siteId: 'site-1', createdBy: 'insp'),
  sessionId: 'sess-1',
  storagePath: 'sites/site-1/scan_sessions/sess-1/a.png',
  contentType: 'image/png',
  sizeBytes: 10,
  sha256: 'a' * 64,
  capturedAt: DateTime(2026, 11, 28, 9),
  position: const GeoPosition(latitude: 33.5, longitude: -7.6, accuracyMeters: 9),
);

AnalysisService service({AppUser user = hse}) => AnalysisService(
      const SurfaceCvAnalyzer(),
      InMemoryRecordRepository<AiObservation>(
          Codecs.aiObservations, () => AuditActor(uid: user.id, role: user.role.name), InMemoryAuditStore()),
      () => user,
    );

void main() {
  test('model invariants: always a hypothesis; manual has no score', () {
    final auto = AiObservation(
      meta: const RecordMeta.draft('s'), imageId: 'i', sessionId: 's', indicator: VisualIndicator.waterStain,
      origin: ObservationOrigin.automatic, box: const NormRect(0.1, 0.1, 0.2, 0.2), confidence: 0.4,
      method: 'surface-cv', methodVersion: '1.0.0', analyzedAt: DateTime(2026),
    );
    expect(auto.validate(), isEmpty);
    expect(auto.verificationStatus, VerificationStatus.suspected);
    expect(auto.sourceType, SourceType.aiHypothesis);
    expect(auto.reviewed(ReviewStatus.dismissed, by: 'x').verificationStatus, VerificationStatus.rejected);
    expect(auto.reviewed(ReviewStatus.confirmedVisual, by: 'x').verificationStatus, VerificationStatus.suspected,
        reason: 'confirming a visual sign never confirms a pipe');
    final back = AiObservation.fromMap('id', {...auto.toFields(), 'site_id': 's'});
    expect(back.box, auto.box);
    expect(back.toFields()['verification_status'], 'suspected');
    expect(back.toFields()['source_type'], 'ai_hypothesis');

    final manualWithScore = AiObservation(
      meta: const RecordMeta.draft('s'), imageId: 'i', sessionId: 's', indicator: VisualIndicator.manhole,
      origin: ObservationOrigin.manual, box: const NormRect(0, 0, 0.5, 0.5), confidence: 0.9,
      method: 'manual', methodVersion: '1', analyzedAt: DateTime(2026),
    );
    expect(manualWithScore.validate(), contains('manual_has_no_ai_score'));
    expect(const NormRect(0.8, 0, 0.5, 0.1).isValid, isFalse);
  });

  test('analysis proposes, saving stores suspected hypotheses with photo provenance', () async {
    final s = service();
    final im = concrete();
    img.fillRect(im, x1: 60, y1: 140, x2: 340, y2: 156, color: img.ColorRgb8(235, 200, 30));
    final outcome = SurfaceCvAnalyzer.analyzeEncoded(Uint8List.fromList(img.encodePng(im)));
    expect(outcome.detections, isNotEmpty);

    final saved = await s.saveDetections(photo, outcome.detections);
    expect(saved, hasLength(outcome.detections.length));
    final o = saved.first;
    expect(o.origin, ObservationOrigin.automatic);
    expect(o.verificationStatus, VerificationStatus.suspected);
    expect(o.method, 'surface-cv');
    expect(o.position, photo.position);
    expect(o.imageCapturedAt, photo.capturedAt);
    expect(o.meta.siteId, 'site-1');
    expect(AnalysisService.alreadyAnalyzed(saved, s.analyzer.info), isTrue);
  });

  test('manual observations and reviews', () async {
    final s = service();
    final m = await s.addManual(photo,
        indicator: VisualIndicator.concreteRepair, box: const NormRect(0.1, 0.2, 0.3, 0.1), comment: ' tranchée ? ');
    expect(m.confidence, isNull);
    expect(m.comment, 'tranchée ?');
    expect(AnalysisService.alreadyAnalyzed([m], s.analyzer.info), isFalse);
    final dismissed = await s.review(m, ReviewStatus.dismissed);
    expect(dismissed.reviewStatus, ReviewStatus.dismissed);
    expect(dismissed.reviewedBy, 'hse-1');
    expect(dismissed.verificationStatus, VerificationStatus.rejected);
  });

  test('review permissions mirror the rules', () {
    AppUser u(UserRole r) => AppUser(id: 'x', email: 'x', displayName: 'x', role: r);
    expect(AnalysisService.canReview(u(UserRole.inspector)), isFalse);
    for (final r in [UserRole.maintenance, UserRole.hse, UserRole.administrator]) {
      expect(AnalysisService.canReview(u(r)), isTrue);
    }
  });
}
