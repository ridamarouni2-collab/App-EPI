import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show compute;
import 'package:image/image.dart' as img;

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
    final mediaId = randomId();
    final stored = await _storage.uploadScanMedia(
      siteId: siteId,
      sessionId: sessionId,
      mediaId: mediaId,
      bytes: bytes,
      contentType: contentType,
      uploadedBy: actor.uid,
    );
    String? thumbPath;
    if (contentType.startsWith('image/')) {
      final thumb = await compute(makeThumbnail, bytes);
      if (thumb != null) {
        try {
          thumbPath = (await _storage.uploadScanMedia(
            siteId: siteId,
            sessionId: sessionId,
            mediaId: '${mediaId}_thumb',
            bytes: thumb,
            contentType: 'image/jpeg',
            uploadedBy: actor.uid,
          )).path;
        } catch (_) {
          // A missing thumbnail only costs bandwidth: the original is used.
        }
      }
    }
    try {
      return await _images.create(
        ScanImage(
          meta: RecordMeta.draft(siteId),
          sessionId: sessionId,
          storagePath: stored.path,
          contentType: stored.contentType,
          sizeBytes: stored.sizeBytes,
          sha256: stored.sha256,
          capturedAt: capturedAt,
          mediaType: contentType.startsWith('video/')
              ? MediaType.video
              : MediaType.photo,
          position: position,
          caption: caption,
          captureSource: captureSource,
          thumbnailPath: thumbPath,
        ),
      );
    } catch (_) {
      for (final p in [stored.path, ?thumbPath]) {
        try {
          await _storage.delete(p);
        } catch (_) {
          // Best effort cleanup; the original error is what matters.
        }
      }
      rethrow;
    }
  }
}

/// 320 px JPEG preview, or null if the image cannot be decoded (e.g. HEIC).
Uint8List? makeThumbnail(Uint8List bytes) {
  final im = img.decodeImage(bytes);
  if (im == null) return null;
  const side = 320;
  final t = math.max(im.width, im.height) > side
      ? img.copyResize(
          im,
          width: im.width >= im.height ? side : null,
          height: im.height > im.width ? side : null,
        )
      : im;
  return Uint8List.fromList(img.encodeJpg(t, quality: 70));
}
