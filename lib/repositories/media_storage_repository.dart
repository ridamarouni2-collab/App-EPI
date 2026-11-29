import 'dart:io' show File;
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as crypto;
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path_provider/path_provider.dart';

/// Accepted media types and their size limits (mirrored in storage.rules).
abstract final class MediaPolicy {
  static const imageTypes = {
    'image/jpeg': 'jpg',
    'image/png': 'png',
    'image/heic': 'heic',
  };
  static const videoTypes = {
    'video/mp4': 'mp4',
    'video/quicktime': 'mov',
    'video/webm': 'webm',
  };
  static const maxImageBytes = 25 * 1024 * 1024;
  static const maxVideoBytes = 500 * 1024 * 1024;
  static const reportType = 'application/pdf';
  static const maxReportBytes = 50 * 1024 * 1024;

  /// Content type from the file signature ("magic bytes"), or null when
  /// unrecognised. More reliable than names, which platforms may omit.
  static String? sniff(Uint8List b) {
    bool at(int offset, List<int> sig) =>
        b.length >= offset + sig.length &&
        [for (var i = 0; i < sig.length; i++) b[offset + i] == sig[i]]
            .every((x) => x);
    if (at(0, const [0xFF, 0xD8, 0xFF])) return 'image/jpeg';
    if (at(0, const [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])) {
      return 'image/png';
    }
    if (at(0, const [0x1A, 0x45, 0xDF, 0xA3])) return 'video/webm';
    if (at(4, 'ftyp'.codeUnits) && b.length >= 12) {
      final brand = String.fromCharCodes(b.sublist(8, 12));
      if (const {'heic', 'heix', 'mif1', 'msf1', 'hevc'}.contains(brand)) {
        return 'image/heic';
      }
      if (brand == 'qt  ') return 'video/quicktime';
      return 'video/mp4';
    }
    return null;
  }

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
  const chars =
      'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789';
  final r = random ?? Random.secure();
  return List.generate(20, (_) => chars[r.nextInt(chars.length)]).join();
}

const drawingTypes = {'image/jpeg': 'jpg', 'image/png': 'png'};
const maxDrawingBytes = 30 * 1024 * 1024;

String? drawingRejectReason(String contentType, int size) {
  if (size <= 0) return 'empty_file';
  if (!drawingTypes.containsKey(contentType)) return 'unsupported_content_type';
  return size > maxDrawingBytes ? 'file_too_large' : null;
}

String drawingPath(String siteId, String drawingId, String contentType) =>
    'sites/$siteId/drawings/$drawingId.${drawingTypes[contentType]}';

String reportPath(String siteId, String reportId) =>
    'sites/$siteId/reports/$reportId.pdf';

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

  /// Uploads an engineering drawing image (JPEG / PNG).
  Future<StoredMedia> uploadDrawing({
    required String siteId,
    required String drawingId,
    required Uint8List bytes,
    required String contentType,
    required String uploadedBy,
  });

  /// Uploads a generated PDF report (write-once).
  Future<StoredMedia> uploadReport({
    required String siteId,
    required String reportId,
    required Uint8List bytes,
    required String uploadedBy,
  });

  Future<Uint8List> download(String path);

  /// A URI a video player can stream from, or null when unsupported.
  Future<Uri?> playbackUri(String path);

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
      siteId: siteId,
      sessionId: sessionId,
      mediaId: mediaId,
      contentType: contentType,
    );
    final hash = sha256Hex(bytes);
    await _storage
        .ref(path)
        .putData(
          bytes,
          SettableMetadata(
            contentType: contentType,
            customMetadata: {
              'uploaded_by': uploadedBy,
              'sha256': hash,
              'site_id': siteId,
            },
          ),
        );
    return StoredMedia(
      path: path,
      contentType: contentType,
      sizeBytes: bytes.length,
      sha256: hash,
    );
  }

  @override
  Future<StoredMedia> uploadDrawing({
    required String siteId,
    required String drawingId,
    required Uint8List bytes,
    required String contentType,
    required String uploadedBy,
  }) async {
    final reason = drawingRejectReason(contentType, bytes.length);
    if (reason != null) throw MediaRejectedException(reason);
    final path = drawingPath(siteId, drawingId, contentType);
    final hash = sha256Hex(bytes);
    await _storage
        .ref(path)
        .putData(
          bytes,
          SettableMetadata(
            contentType: contentType,
            customMetadata: {
              'uploaded_by': uploadedBy,
              'sha256': hash,
              'site_id': siteId,
            },
          ),
        );
    return StoredMedia(
      path: path,
      contentType: contentType,
      sizeBytes: bytes.length,
      sha256: hash,
    );
  }

  @override
  Future<StoredMedia> uploadReport({
    required String siteId,
    required String reportId,
    required Uint8List bytes,
    required String uploadedBy,
  }) async {
    if (bytes.length > MediaPolicy.maxReportBytes) {
      throw const MediaRejectedException('file_too_large');
    }
    final path = reportPath(siteId, reportId);
    final hash = sha256Hex(bytes);
    await _storage
        .ref(path)
        .putData(
          bytes,
          SettableMetadata(
            contentType: MediaPolicy.reportType,
            customMetadata: {
              'uploaded_by': uploadedBy,
              'sha256': hash,
              'site_id': siteId,
            },
          ),
        );
    return StoredMedia(
      path: path,
      contentType: MediaPolicy.reportType,
      sizeBytes: bytes.length,
      sha256: hash,
    );
  }

  @override
  Future<Uint8List> download(String path) async {
    final data = await _storage.ref(path).getData(MediaPolicy.maxVideoBytes);
    if (data == null) throw StateError('Empty object at $path');
    return data;
  }

  @override
  Future<Uri?> playbackUri(String path) async =>
      Uri.parse(await _storage.ref(path).getDownloadURL());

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
      siteId: siteId,
      sessionId: sessionId,
      mediaId: mediaId,
      contentType: contentType,
    );
    objects[path] = Uint8List.fromList(bytes);
    return StoredMedia(
      path: path,
      contentType: contentType,
      sizeBytes: bytes.length,
      sha256: sha256Hex(bytes),
    );
  }

  @override
  Future<StoredMedia> uploadDrawing({
    required String siteId,
    required String drawingId,
    required Uint8List bytes,
    required String contentType,
    required String uploadedBy,
  }) async {
    final reason = drawingRejectReason(contentType, bytes.length);
    if (reason != null) throw MediaRejectedException(reason);
    final path = drawingPath(siteId, drawingId, contentType);
    objects[path] = Uint8List.fromList(bytes);
    return StoredMedia(
      path: path,
      contentType: contentType,
      sizeBytes: bytes.length,
      sha256: sha256Hex(bytes),
    );
  }

  @override
  Future<StoredMedia> uploadReport({
    required String siteId,
    required String reportId,
    required Uint8List bytes,
    required String uploadedBy,
  }) async {
    if (bytes.length > MediaPolicy.maxReportBytes) {
      throw const MediaRejectedException('file_too_large');
    }
    final path = reportPath(siteId, reportId);
    objects[path] = Uint8List.fromList(bytes);
    return StoredMedia(
      path: path,
      contentType: MediaPolicy.reportType,
      sizeBytes: bytes.length,
      sha256: sha256Hex(bytes),
    );
  }

  @override
  Future<Uint8List> download(String path) async =>
      objects[path] ?? (throw StateError('No object at $path'));

  @override
  Future<Uri?> playbackUri(String path) async {
    final bytes = objects[path];
    if (bytes == null || kIsWeb) return null;
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/${path.replaceAll('/', '_')}');
    if (!await file.exists()) await file.writeAsBytes(bytes, flush: true);
    return file.uri;
  }

  @override
  Future<void> delete(String path) async => objects.remove(path);
}
