import 'dart:typed_data';

import '../models/geo.dart';
import '../models/record_meta.dart';
import '../models/scan_image.dart';
import 'media_storage_repository.dart';
import 'record_repository.dart';

/// Stores a captured photo / video and its `scan_images` record together.
/// If the record cannot be written, the uploaded binary is removed so no
/// orphan files remain in Storage.
class MediaService {
  MediaService(this._storage, this._images, this._actor);

  final MediaStorageRepository _storage;
  final RecordRepository<ScanImage> _images;
  final AuditActor? Function() _actor;

  Future<ScanImage> addToSession({
    required String siteId,
    required String sessionId,
    required Uint8List bytes,
    required String contentType,
    required DateTime capturedAt,
    GeoPosition? position,
    String? caption,
    CaptureSource captureSource = CaptureSource.camera,
  }) async {
    final actor = _actor() ?? (throw const NotSignedInException());
    final stored = await _storage.uploadScanMedia(
      siteId: siteId,
      sessionId: sessionId,
      mediaId: randomId(),
      bytes: bytes,
      contentType: contentType,
      uploadedBy: actor.uid,
    );
    try {
      return await _images.create(ScanImage(
        meta: RecordMeta.draft(siteId),
        sessionId: sessionId,
        storagePath: stored.path,
        contentType: stored.contentType,
        sizeBytes: stored.sizeBytes,
        sha256: stored.sha256,
        capturedAt: capturedAt,
        mediaType: contentType.startsWith('video/') ? MediaType.video : MediaType.photo,
        position: position,
        caption: caption,
        captureSource: captureSource,
      ));
    } catch (_) {
      try {
        await _storage.delete(stored.path);
      } catch (_) {
        // Best effort cleanup; the original error is what matters.
      }
      rethrow;
    }
  }
}
