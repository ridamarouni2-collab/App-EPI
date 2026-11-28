import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/backend/repository_providers.dart';
import '../../../core/vision/surface_cv_analyzer.dart';
import '../../../core/vision/visual_analyzer.dart';
import '../../../models/ai_observation.dart';
import '../../../models/app_user.dart';
import '../../../models/record_meta.dart';
import '../../../models/scan_image.dart';
import '../../../repositories/record_repository.dart';
import '../../authentication/application/auth_providers.dart';

/// The on-device analyzer in use. A trained TensorFlow Lite detector can
/// replace it by implementing [VisualAnalyzer] (see docs/AI_MODEL.md).
final visualAnalyzerProvider = Provider<VisualAnalyzer>((ref) => const SurfaceCvAnalyzer());

final siteObservationsProvider = StreamProvider.family<List<AiObservation>, String>(
  (ref, siteId) => ref.watch(aiObservationsRepositoryProvider).watchBySite(siteId),
);

final imageObservationsProvider =
    Provider.family<AsyncValue<List<AiObservation>>, ({String siteId, String imageId})>(
  (ref, k) => ref.watch(siteObservationsProvider(k.siteId)).whenData(
        (all) => all.where((o) => o.imageId == k.imageId).toList(),
      ),
);

final analysisServiceProvider = Provider<AnalysisService>((ref) => AnalysisService(
      ref.watch(visualAnalyzerProvider),
      ref.watch(aiObservationsRepositoryProvider),
      () => ref.read(currentUserProvider),
    ));

class AnalysisService {
  AnalysisService(this.analyzer, this._observations, this._user, {DateTime Function()? clock})
      : _clock = clock ?? DateTime.now;

  final VisualAnalyzer analyzer;
  final RecordRepository<AiObservation> _observations;
  final AppUser? Function() _user;
  final DateTime Function() _clock;

  static const manualMethod = 'manual';

  /// Roles allowed to review hypotheses (mirrors firestore.rules).
  static bool canReview(AppUser? u) =>
      u != null && (u.role == UserRole.maintenance || u.role == UserRole.hse || u.role == UserRole.administrator);

  /// True when this analyzer version already produced saved results for the image.
  static bool alreadyAnalyzed(List<AiObservation> existing, AnalyzerInfo info) => existing.any((o) =>
      o.origin == ObservationOrigin.automatic && o.method == info.id && o.methodVersion == info.version);

  /// Runs the analyzer. Nothing is stored: the user chooses what to keep.
  Future<AnalysisOutcome> analyze(Uint8List bytes) => analyzer.analyze(bytes);

  /// Stores the selected detections as hypotheses (`suspected`).
  Future<List<AiObservation>> saveDetections(ScanImage image, List<Detection> detections) async {
    final now = _clock();
    final saved = <AiObservation>[];
    for (final d in detections) {
      saved.add(await _observations.create(AiObservation(
        meta: RecordMeta.draft(image.meta.siteId),
        imageId: image.meta.id,
        sessionId: image.sessionId,
        indicator: d.indicator,
        origin: ObservationOrigin.automatic,
        box: d.box,
        confidence: d.score,
        method: analyzer.info.id,
        methodVersion: analyzer.info.version,
        analyzedAt: now,
        details: d.details,
        position: image.position,
        imageCapturedAt: image.capturedAt,
      )));
    }
    return saved;
  }

  /// A person's own observation: no AI score, still only a surface sign.
  Future<AiObservation> addManual(
    ScanImage image, {
    required VisualIndicator indicator,
    required NormRect box,
    String? comment,
  }) =>
      _observations.create(AiObservation(
        meta: RecordMeta.draft(image.meta.siteId),
        imageId: image.meta.id,
        sessionId: image.sessionId,
        indicator: indicator,
        origin: ObservationOrigin.manual,
        box: box,
        method: manualMethod,
        methodVersion: '1',
        analyzedAt: _clock(),
        position: image.position,
        imageCapturedAt: image.capturedAt,
        comment: (comment == null || comment.trim().isEmpty) ? null : comment.trim(),
      ));

  Future<AiObservation> review(AiObservation o, ReviewStatus status, {String? comment}) {
    final user = _user() ?? (throw const NotSignedInException());
    return _observations.update(o.reviewed(status,
        by: user.id, comment: (comment == null || comment.trim().isEmpty) ? null : comment.trim()));
  }
}
