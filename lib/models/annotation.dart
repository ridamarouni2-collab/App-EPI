import 'firestore_fields.dart';

enum AnnotationKind { freehand, arrow, circle, label }

/// Point in image space, normalized to 0..1 so it is independent of the
/// display size and of the image resolution.
class NormPoint {
  const NormPoint(this.x, this.y);
  final double x;
  final double y;

  Map<String, Object?> toMap() => {'x': _round(x), 'y': _round(y)};

  static double _round(double v) => (v.clamp(0.0, 1.0) * 10000).roundToDouble() / 10000;

  static NormPoint? fromMap(Map<String, Object?> m) {
    final x = Fields.doubleOrNull(m['x']);
    final y = Fields.doubleOrNull(m['y']);
    return x == null || y == null ? null : NormPoint(x, y);
  }

  @override
  bool operator ==(Object other) => other is NormPoint && other.x == x && other.y == y;
  @override
  int get hashCode => Object.hash(x, y);
}

/// A manual mark drawn by a person on top of a photo. Annotations are a
/// separate vector layer: the original image (and its SHA-256) never change.
class Annotation {
  const Annotation({
    required this.kind,
    required this.points,
    required this.color,
    this.text,
  });

  static const maxPerImage = 100;
  static const maxPointsPerStroke = 300;
  static const maxTextLength = 120;

  final AnnotationKind kind;

  /// freehand: the path; arrow: [tail, head]; circle: [center, edge];
  /// label: [anchor].
  final List<NormPoint> points;

  /// ARGB color value.
  final int color;
  final String? text;

  Map<String, Object?> toMap() => {
        'kind': Fields.enumWire(kind),
        'points': [for (final p in points) p.toMap()],
        'color': color,
        if (text != null) 'text': text,
      };

  static Annotation? fromMap(Map<String, Object?> m) {
    final kind = Fields.enumOrNull(AnnotationKind.values, m['kind']);
    if (kind == null) return null;
    final points = Fields.maps(m['points']).map(NormPoint.fromMap).whereType<NormPoint>().toList();
    if (points.isEmpty) return null;
    return Annotation(
      kind: kind,
      points: points,
      color: Fields.integer(m['color'], 0xFFF39C12),
      text: Fields.stringOrNull(m['text']),
    );
  }

  static List<Annotation> listFrom(Object? raw) =>
      Fields.maps(raw).map(fromMap).whereType<Annotation>().toList(growable: false);

  /// Reduces a freehand path to at most [maxPointsPerStroke] points.
  static List<NormPoint> simplify(List<NormPoint> pts) {
    if (pts.length <= maxPointsPerStroke) return pts;
    final step = pts.length / maxPointsPerStroke;
    return [for (var i = 0; i < maxPointsPerStroke - 1; i++) pts[(i * step).floor()], pts.last];
  }

  List<String> validate() => [
        if (kind == AnnotationKind.label && (text ?? '').trim().isEmpty) 'label_text_required',
        if ((text ?? '').length > maxTextLength) 'label_too_long',
        if (points.length > maxPointsPerStroke) 'too_many_points',
        if (kind == AnnotationKind.arrow && points.length != 2) 'arrow_needs_2_points',
        if (kind == AnnotationKind.circle && points.length != 2) 'circle_needs_2_points',
      ];
}
