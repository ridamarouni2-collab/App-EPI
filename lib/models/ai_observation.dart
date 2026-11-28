import 'firestore_fields.dart';
import 'geo.dart';
import 'pipe_enums.dart';
import 'record_meta.dart';
import 'verification_status.dart';

/// Visible surface indicators (never the buried pipe itself).
enum VisualIndicator {
  inspectionCover,
  manhole,
  concreteRepair,
  surfaceCrack,
  waterStain,
  pipeAccessPoint,
  surfaceMarking,
}

enum ObservationOrigin {
  /// Produced by an on-device analyzer: a hypothesis with a score.
  automatic,

  /// Drawn by a person on the photo: no AI score.
  manual,
}

/// Human review of the *visual* sign (e.g. "this is indeed a cover").
/// Confirming a sign never confirms a pipe.
enum ReviewStatus { pending, confirmedVisual, dismissed }

/// Rectangle normalized to the image (0..1).
class NormRect {
  const NormRect(this.x, this.y, this.w, this.h);
  final double x;
  final double y;
  final double w;
  final double h;

  bool get isValid => x >= 0 && y >= 0 && w > 0 && h > 0 && x + w <= 1.0001 && y + h <= 1.0001;

  static double _r(double v) => (v * 10000).roundToDouble() / 10000;

  Map<String, Object?> toMap() => {'x': _r(x), 'y': _r(y), 'w': _r(w), 'h': _r(h)};

  static NormRect fromMap(Object? raw) {
    final m = Fields.map(raw);
    double v(String k) => Fields.doubleOrNull(m[k]) ?? 0;
    return NormRect(v('x'), v('y'), v('w'), v('h'));
  }

  @override
  bool operator ==(Object other) =>
      other is NormRect && other.x == x && other.y == y && other.w == w && other.h == h;
  @override
  int get hashCode => Object.hash(x, y, w, h);
}

class AiObservation implements SiteRecord {
  const AiObservation({
    required this.meta,
    required this.imageId,
    required this.sessionId,
    required this.indicator,
    required this.origin,
    required this.box,
    required this.method,
    required this.methodVersion,
    required this.analyzedAt,
    this.confidence,
    this.details = const {},
    this.position,
    this.imageCapturedAt,
    this.reviewStatus = ReviewStatus.pending,
    this.reviewedBy,
    this.reviewComment,
    this.comment,
  });

  @override
  final RecordMeta meta;
  final String imageId;
  final String sessionId;
  final VisualIndicator indicator;
  final ObservationOrigin origin;
  final NormRect box;

  /// Analyzer score in 0..1 (null for manual observations). Heuristic
  /// analyzers produce uncalibrated scores; see [method].
  final double? confidence;

  /// Analyzer id (e.g. `surface-cv`) or `manual`.
  final String method;
  final String methodVersion;
  final DateTime analyzedAt;

  /// Measurements behind the hypothesis (e.g. hue, contrast, radius).
  final Map<String, Object?> details;

  /// Copied from the photo when it had a GPS fix.
  final GeoPosition? position;
  final DateTime? imageCapturedAt;
  final ReviewStatus reviewStatus;
  final String? reviewedBy;
  final String? reviewComment;
  final String? comment;

  /// Always a hypothesis; dismissed observations become `rejected`.
  VerificationStatus get verificationStatus =>
      reviewStatus == ReviewStatus.dismissed ? VerificationStatus.rejected : VerificationStatus.suspected;

  SourceType get sourceType =>
      origin == ObservationOrigin.automatic ? SourceType.aiHypothesis : SourceType.visualObservation;

  @override
  String get auditLabel => '${Fields.enumWire(indicator)}@$imageId';

  @override
  List<String> validate() => [
        if (imageId.isEmpty) 'image_required',
        if (!box.isValid) 'invalid_box',
        if (origin == ObservationOrigin.automatic && confidence == null) 'confidence_required',
        if (origin == ObservationOrigin.manual && confidence != null) 'manual_has_no_ai_score',
        if (confidence != null && (confidence! < 0 || confidence! > 1)) 'confidence_out_of_range',
        if (reviewStatus != ReviewStatus.pending && (reviewedBy ?? '').isEmpty) 'reviewer_required',
      ];

  @override
  Map<String, Object?> toFields() => {
        'image_id': imageId,
        'session_id': sessionId,
        'indicator': Fields.enumWire(indicator),
        'origin': Fields.enumWire(origin),
        'box': box.toMap(),
        'confidence': confidence == null ? null : (confidence! * 1000).roundToDouble() / 1000,
        'method': method,
        'method_version': methodVersion,
        'analyzed_at': Fields.timestamp(analyzedAt),
        'details': details,
        'position': position?.toMap(),
        'image_captured_at': Fields.timestamp(imageCapturedAt),
        'review_status': Fields.enumWire(reviewStatus),
        'reviewed_by': reviewedBy,
        'review_comment': reviewComment,
        'comment': comment,
        'source_type': Fields.enumWire(sourceType),
        'verification_status': verificationStatus.firestoreValue,
      };

  factory AiObservation.fromMap(String id, Map<String, Object?> m) => AiObservation(
        meta: RecordMeta.fromMap(id, m),
        imageId: Fields.string(m['image_id']),
        sessionId: Fields.string(m['session_id']),
        indicator: Fields.enumFrom(VisualIndicator.values, m['indicator'], VisualIndicator.surfaceMarking),
        origin: Fields.enumFrom(ObservationOrigin.values, m['origin'], ObservationOrigin.automatic),
        box: NormRect.fromMap(m['box']),
        confidence: Fields.doubleOrNull(m['confidence']),
        method: Fields.string(m['method']),
        methodVersion: Fields.string(m['method_version']),
        analyzedAt: Fields.date(m['analyzed_at']) ?? DateTime.fromMillisecondsSinceEpoch(0),
        details: Fields.map(m['details']),
        position: GeoPosition.fromMap(m['position']),
        imageCapturedAt: Fields.date(m['image_captured_at']),
        reviewStatus: Fields.enumFrom(ReviewStatus.values, m['review_status'], ReviewStatus.pending),
        reviewedBy: Fields.stringOrNull(m['reviewed_by']),
        reviewComment: Fields.stringOrNull(m['review_comment']),
        comment: Fields.stringOrNull(m['comment']),
      );

  AiObservation reviewed(ReviewStatus status, {required String by, String? comment}) => AiObservation(
        meta: meta,
        imageId: imageId,
        sessionId: sessionId,
        indicator: indicator,
        origin: origin,
        box: box,
        confidence: confidence,
        method: method,
        methodVersion: methodVersion,
        analyzedAt: analyzedAt,
        details: details,
        position: position,
        imageCapturedAt: imageCapturedAt,
        reviewStatus: status,
        reviewedBy: by,
        reviewComment: comment,
        comment: this.comment,
      );
}
