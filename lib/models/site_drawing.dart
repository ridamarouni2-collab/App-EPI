import 'firestore_fields.dart';
import 'geo.dart';
import 'record_meta.dart';

/// Two image pixels matched to their known local coordinates.
class DrawingCalibration {
  const DrawingCalibration({
    required this.imageA,
    required this.localA,
    required this.imageB,
    required this.localB,
  });

  /// Pixel coordinates in the drawing image (x right, y down).
  final RoutePoint imageA;
  final RoutePoint imageB;

  /// Local site coordinates in metres (x east/right, y north/up).
  final RoutePoint localA;
  final RoutePoint localB;

  Map<String, Object?> toMap() => {
        'image_a': imageA.toMap(),
        'local_a': localA.toMap(),
        'image_b': imageB.toMap(),
        'local_b': localB.toMap(),
      };

  static DrawingCalibration? fromMap(Object? raw) {
    final m = Fields.map(raw);
    final ia = RoutePoint.fromMap(Fields.map(m['image_a']));
    final la = RoutePoint.fromMap(Fields.map(m['local_a']));
    final ib = RoutePoint.fromMap(Fields.map(m['image_b']));
    final lb = RoutePoint.fromMap(Fields.map(m['local_b']));
    if (ia == null || la == null || ib == null || lb == null) return null;
    return DrawingCalibration(imageA: ia, localA: la, imageB: ib, localB: lb);
  }
}

/// Imported engineering drawing (plan / as-built) shown under the network.
/// The image is stored in Storage; [calibration] places it on the grid.
class SiteDrawing implements SiteRecord {
  const SiteDrawing({
    required this.meta,
    required this.name,
    required this.storagePath,
    required this.contentType,
    required this.sha256,
    required this.widthPx,
    required this.heightPx,
    this.drawingNumber,
    this.revision,
    this.calibration,
  });

  @override
  final RecordMeta meta;
  final String name;
  final String? drawingNumber;
  final String? revision;
  final String storagePath;
  final String contentType;
  final String sha256;
  final int widthPx;
  final int heightPx;

  /// Null until the drawing has been calibrated (then it can be displayed).
  final DrawingCalibration? calibration;

  bool get isCalibrated => calibration != null;

  @override
  String get auditLabel => drawingNumber == null ? name : '$name ($drawingNumber)';

  @override
  List<String> validate() => [
        if (name.trim().isEmpty) 'name_required',
        if (widthPx <= 0 || heightPx <= 0) 'invalid_image_size',
        if (calibration != null && calibration!.imageA == calibration!.imageB) 'calibration_points_identical',
        if (calibration != null && calibration!.localA == calibration!.localB) 'calibration_points_identical',
      ];

  @override
  Map<String, Object?> toFields() => {
        'name': name,
        'drawing_number': drawingNumber,
        'revision': revision,
        'storage_path': storagePath,
        'content_type': contentType,
        'sha256': sha256,
        'width_px': widthPx,
        'height_px': heightPx,
        'calibration': calibration?.toMap(),
      };

  factory SiteDrawing.fromMap(String id, Map<String, Object?> m) => SiteDrawing(
        meta: RecordMeta.fromMap(id, m),
        name: Fields.string(m['name']),
        drawingNumber: Fields.stringOrNull(m['drawing_number']),
        revision: Fields.stringOrNull(m['revision']),
        storagePath: Fields.string(m['storage_path']),
        contentType: Fields.string(m['content_type']),
        sha256: Fields.string(m['sha256']),
        widthPx: Fields.integer(m['width_px']),
        heightPx: Fields.integer(m['height_px']),
        calibration: DrawingCalibration.fromMap(m['calibration']),
      );

  SiteDrawing withCalibration(DrawingCalibration c) => SiteDrawing(
        meta: meta,
        name: name,
        drawingNumber: drawingNumber,
        revision: revision,
        storagePath: storagePath,
        contentType: contentType,
        sha256: sha256,
        widthPx: widthPx,
        heightPx: heightPx,
        calibration: c,
      );
}
