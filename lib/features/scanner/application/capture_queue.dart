import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/backend/repository_providers.dart';
import '../../../core/services/location_service.dart';
import '../../../models/scan_image.dart';
import '../../../repositories/media_storage_repository.dart';
import 'scan_providers.dart';

enum CaptureStatus { uploading, done, failed }

class CaptureItem {
  const CaptureItem({
    required this.id,
    required this.contentType,
    required this.bytes,
    required this.capturedAt,
    required this.source,
    this.status = CaptureStatus.uploading,
    this.error,
    this.locationFailure,
    this.hasPosition = false,
  });

  final String id;
  final String contentType;
  final Uint8List bytes;
  final DateTime capturedAt;
  final CaptureSource source;
  final CaptureStatus status;

  /// Error code (e.g. `file_too_large`, `upload_failed`).
  final String? error;
  final LocationFailure? locationFailure;
  final bool hasPosition;

  bool get isVideo => contentType.startsWith('video/');

  CaptureItem copyWith({
    CaptureStatus? status,
    String? error,
    LocationFailure? locationFailure,
    bool? hasPosition,
  }) =>
      CaptureItem(
        id: id,
        contentType: contentType,
        bytes: bytes,
        capturedAt: capturedAt,
        source: source,
        status: status ?? this.status,
        error: error,
        locationFailure: locationFailure ?? this.locationFailure,
        hasPosition: hasPosition ?? this.hasPosition,
      );
}

final captureQueueProvider =
    NotifierProvider.family<CaptureQueue, List<CaptureItem>, SessionKey>(CaptureQueue.new);

/// Uploads captured media one by one. Bytes stay in memory until the upload
/// succeeds so that a failed upload can be retried without losing evidence.
class CaptureQueue extends Notifier<List<CaptureItem>> {
  CaptureQueue(this.key);

  final SessionKey key;
  var _seq = 0;

  @override
  List<CaptureItem> build() => const [];

  int get doneCount => state.where((i) => i.status == CaptureStatus.done).length;

  void _replace(CaptureItem item) =>
      state = [for (final i in state) i.id == item.id ? item : i];

  /// Queues a capture. [capturedAt] is the moment the shutter was pressed.
  Future<void> submit({
    required Uint8List bytes,
    required String contentType,
    required DateTime capturedAt,
    CaptureSource source = CaptureSource.camera,
  }) async {
    final item = CaptureItem(
      id: 'cap-${_seq++}',
      contentType: contentType,
      bytes: bytes,
      capturedAt: capturedAt,
      source: source,
    );
    state = [...state, item];
    await _upload(item);
  }

  Future<void> retry(String id) async {
    final item = state.firstWhere((i) => i.id == id);
    final pending = item.copyWith(status: CaptureStatus.uploading);
    _replace(pending);
    await _upload(pending);
  }

  Future<void> _upload(CaptureItem item) async {
    // Gallery imports: the position of the phone now says nothing about
    // where the picture was taken, so none is recorded.
    final fix = item.source == CaptureSource.camera
        ? await ref.read(locationServiceProvider).currentFix(timeout: const Duration(seconds: 5))
        : null;
    try {
      await ref.read(mediaServiceProvider).addToSession(
            siteId: key.siteId,
            sessionId: key.sessionId,
            bytes: item.bytes,
            contentType: item.contentType,
            capturedAt: item.capturedAt,
            position: fix?.position,
            captureSource: item.source,
          );
      _replace(item.copyWith(
        status: CaptureStatus.done,
        hasPosition: fix?.hasPosition ?? false,
        locationFailure: fix?.failure,
      ));
    } on MediaRejectedException catch (e) {
      _replace(item.copyWith(status: CaptureStatus.failed, error: e.reason));
    } catch (_) {
      _replace(item.copyWith(status: CaptureStatus.failed, error: 'upload_failed'));
    }
  }
}
