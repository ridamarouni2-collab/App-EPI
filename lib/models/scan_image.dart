import 'firestore_fields.dart';
import 'geo.dart';
import 'record_meta.dart';

enum MediaType { photo, video }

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

  @override
  String get auditLabel => storagePath.split('/').last;

  @override
  List<String> validate() => [
        if (sessionId.isEmpty) 'session_required',
        if (storagePath.isEmpty) 'storage_path_required',
        if (sizeBytes <= 0) 'empty_file',
        if (!RegExp(r'^[a-f0-9]{64}$').hasMatch(sha256)) 'invalid_sha256',
        if (mediaType == MediaType.photo && !contentType.startsWith('image/')) 'content_type_mismatch',
        if (mediaType == MediaType.video && !contentType.startsWith('video/')) 'content_type_mismatch',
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
      };

  factory ScanImage.fromMap(String id, Map<String, Object?> m) => ScanImage(
        meta: RecordMeta.fromMap(id, m),
        sessionId: Fields.string(m['session_id']),
        storagePath: Fields.string(m['storage_path']),
        contentType: Fields.string(m['content_type']),
        sizeBytes: Fields.integer(m['size_bytes']),
        sha256: Fields.string(m['sha256']),
        capturedAt: Fields.date(m['captured_at']) ?? DateTime.fromMillisecondsSinceEpoch(0),
        mediaType: Fields.enumFrom(MediaType.values, m['media_type'], MediaType.photo),
        position: GeoPosition.fromMap(m['position']),
        caption: Fields.stringOrNull(m['caption']),
      );
}
