import 'annotation.dart';
import 'firestore_fields.dart';
import 'geo.dart';
import 'record_meta.dart';

enum MediaType { photo, video }

/// How the media entered the app. Gallery imports have no trusted capture
/// time or position from this app.
enum CaptureSource { camera, gallery }

/// Metadata of a photo / video stored in Firebase Storage.
/// The binary lives at [storagePath]; [sha256] lets reports prove integrity.
class ScanImage implements SiteRecord {
  const ScanImage({
    required this.meta,
    required this.sessionId,
    required this.storagePath,
    required this.contentType,
    required this.sizeBytes,
    required this.sha256,
    required this.capturedAt,
    this.mediaType = MediaType.photo,
    this.position,
    this.caption,
    this.captureSource = CaptureSource.camera,
    this.annotations = const [],
    this.thumbnailPath,
  });

  @override
  final RecordMeta meta;
  final String sessionId;
  final String storagePath;
  final String contentType;
  final int sizeBytes;
  final String sha256;
  final DateTime capturedAt;
  final MediaType mediaType;
  final GeoPosition? position;
  final String? caption;
  final CaptureSource captureSource;

  /// Small JPEG preview for grids (the original stays the evidence).
  final String? thumbnailPath;

  /// Manual vector marks drawn over the image (never baked into the file).
  final List<Annotation> annotations;

  @override
  String get auditLabel => storagePath.split('/').last;

  @override
  List<String> validate() => [
    if (sessionId.isEmpty) 'session_required',
    if (storagePath.isEmpty) 'storage_path_required',
    if (sizeBytes <= 0) 'empty_file',
    if (!RegExp(r'^[a-f0-9]{64}$').hasMatch(sha256)) 'invalid_sha256',
    if (mediaType == MediaType.photo && !contentType.startsWith('image/'))
      'content_type_mismatch',
    if (mediaType == MediaType.video && !contentType.startsWith('video/'))
      'content_type_mismatch',
    if (annotations.length > Annotation.maxPerImage) 'too_many_annotations',
    if (annotations.isNotEmpty && mediaType != MediaType.photo)
      'annotations_only_on_photos',
    for (final a in annotations) ...a.validate(),
  ];

  @override
  Map<String, Object?> toFields() => {
    'session_id': sessionId,
    'storage_path': storagePath,
    'content_type': contentType,
    'size_bytes': sizeBytes,
    'sha256': sha256,
    'captured_at': Fields.timestamp(capturedAt),
    'media_type': Fields.enumWire(mediaType),
    'position': position?.toMap(),
    'caption': caption,
    'capture_source': Fields.enumWire(captureSource),
    'thumbnail_path': thumbnailPath,
    'annotations': [for (final a in annotations) a.toMap()],
  };

  factory ScanImage.fromMap(String id, Map<String, Object?> m) => ScanImage(
    meta: RecordMeta.fromMap(id, m),
    sessionId: Fields.string(m['session_id']),
    storagePath: Fields.string(m['storage_path']),
    contentType: Fields.string(m['content_type']),
    sizeBytes: Fields.integer(m['size_bytes']),
    sha256: Fields.string(m['sha256']),
    capturedAt:
        Fields.date(m['captured_at']) ?? DateTime.fromMillisecondsSinceEpoch(0),
    mediaType: Fields.enumFrom(
      MediaType.values,
      m['media_type'],
      MediaType.photo,
    ),
    position: GeoPosition.fromMap(m['position']),
    caption: Fields.stringOrNull(m['caption']),
    captureSource: Fields.enumFrom(
      CaptureSource.values,
      m['capture_source'],
      CaptureSource.camera,
    ),
    annotations: Annotation.listFrom(m['annotations']),
    thumbnailPath: Fields.stringOrNull(m['thumbnail_path']),
  );

  bool get isVideo => mediaType == MediaType.video;

  ScanImage copyWith({List<Annotation>? annotations, String? caption}) =>
      ScanImage(
        meta: meta,
        sessionId: sessionId,
        storagePath: storagePath,
        contentType: contentType,
        sizeBytes: sizeBytes,
        sha256: sha256,
        capturedAt: capturedAt,
        mediaType: mediaType,
        position: position,
        caption: caption ?? this.caption,
        captureSource: captureSource,
        annotations: annotations ?? this.annotations,
        thumbnailPath: thumbnailPath,
      );
}
