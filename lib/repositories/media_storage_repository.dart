import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as crypto;
import 'package:firebase_storage/firebase_storage.dart';

/// Accepted media types and their size limits (mirrored in storage.rules).
abstract final class MediaPolicy {
  static const imageTypes = {'image/jpeg': 'jpg', 'image/png': 'png', 'image/heic': 'heic'};
  static const videoTypes = {'video/mp4': 'mp4', 'video/quicktime': 'mov'};
  static const maxImageBytes = 25 * 1024 * 1024;
  static const maxVideoBytes = 500 * 1024 * 1024;
  static const reportType = 'application/pdf';
  static const maxReportBytes = 50 * 1024 * 1024;

  static String? extensionFor(String contentType) =>
      imageTypes[contentType] ?? videoTypes[contentType];

  static String? rejectReason(String contentType, int size) {
    if (size <= 0) return 'empty_file';
    if (imageTypes.containsKey(contentType)) {
      return size > maxImageBytes ? 'file_too_large' : null;
    }
    if (videoTypes.containsKey(contentType)) {
      return size > maxVideoBytes ? 'file_too_large' : null;
    }
    return 'unsupported_content_type';
  }
}

class MediaRejectedException implements Exception {
  const MediaRejectedException(this.reason);
  final String reason;
  @override
  String toString() => 'MediaRejectedException($reason)';
}

class StoredMedia {
  const StoredMedia({
    required this.path,
    required this.contentType,
    required this.sizeBytes,
    required this.sha256,
  });

  final String path;
  final String contentType;
  final int sizeBytes;
  final String sha256;
}

String sha256Hex(Uint8List bytes) => crypto.sha256.convert(bytes).toString();

/// Random, URL-safe id (same alphabet / length as Firestore auto-ids).
String randomId([Random? random]) {
  const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789';
  final r = random ?? Random.secure();
  return List.generate(20, (_) => chars[r.nextInt(chars.length)]).join();
}

String scanMediaPath({
  required String siteId,
  required String sessionId,
  required String mediaId,
  required String contentType,
}) =>
    'sites/$siteId/scan_sessions/$sessionId/$mediaId.${MediaPolicy.extensionFor(contentType)}';

abstract class MediaStorageRepository {
  /// Uploads scan media. Throws [MediaRejectedException] for invalid input.
  Future<StoredMedia> uploadScanMedia({
    required String siteId,
    required String sessionId,
    required String mediaId,
    required Uint8List bytes,
    required String contentType,
    required String uploadedBy,
  });

  Future<Uint8List> download(String path);

  Future<void> delete(String path);
}

class FirebaseMediaStorageRepository implements MediaStorageRepository {
  FirebaseMediaStorageRepository(this._storage);

  final FirebaseStorage _storage;

  @override
  Future<StoredMedia> uploadScanMedia({
    required String siteId,
    required String sessionId,
    required String mediaId,
    required Uint8List bytes,
    required String contentType,
    required String uploadedBy,
  }) async {
    final reason = MediaPolicy.rejectReason(contentType, bytes.length);
    if (reason != null) throw MediaRejectedException(reason);
    final path = scanMediaPath(
        siteId: siteId, sessionId: sessionId, mediaId: mediaId, contentType: contentType);
    final hash = sha256Hex(bytes);
    await _storage.ref(path).putData(
          bytes,
          SettableMetadata(
            contentType: contentType,
            customMetadata: {'uploaded_by': uploadedBy, 'sha256': hash, 'site_id': siteId},
          ),
        );
    return StoredMedia(path: path, contentType: contentType, sizeBytes: bytes.length, sha256: hash);
  }

  @override
  Future<Uint8List> download(String path) async {
    final data = await _storage.ref(path).getData(MediaPolicy.maxVideoBytes);
    if (data == null) throw StateError('Empty object at $path');
    return data;
  }

  @override
  Future<void> delete(String path) => _storage.ref(path).delete();
}

/// Demo-mode storage: bytes kept in memory only.
class InMemoryMediaStorageRepository implements MediaStorageRepository {
  final Map<String, Uint8List> objects = {};

  @override
  Future<StoredMedia> uploadScanMedia({
    required String siteId,
    required String sessionId,
    required String mediaId,
    required Uint8List bytes,
    required String contentType,
    required String uploadedBy,
  }) async {
    final reason = MediaPolicy.rejectReason(contentType, bytes.length);
    if (reason != null) throw MediaRejectedException(reason);
    final path = scanMediaPath(
        siteId: siteId, sessionId: sessionId, mediaId: mediaId, contentType: contentType);
    objects[path] = Uint8List.fromList(bytes);
    return StoredMedia(
        path: path, contentType: contentType, sizeBytes: bytes.length, sha256: sha256Hex(bytes));
  }

  @override
  Future<Uint8List> download(String path) async =>
      objects[path] ?? (throw StateError('No object at $path'));

  @override
  Future<void> delete(String path) async => objects.remove(path);
}
