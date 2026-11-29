import 'dart:io' show Directory;
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path_provider/path_provider.dart';

import '../../../core/backend/backend.dart';
import '../../../core/backend/repository_providers.dart';
import '../../../repositories/pending_capture_store.dart';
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
  }) => CaptureItem(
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

/// Where captures wait until they are stored. Files with Firebase (survives
/// app restarts); memory in demo mode, whose data is not persisted anyway.
final pendingCaptureStoreProvider = Provider<PendingCaptureStore>((ref) {
  if (kIsWeb || !ref.watch(backendProvider).isFirebase) {
    return InMemoryPendingCaptureStore();
  }
  return FilePendingCaptureStore(
    () async => Directory(
      '${(await getApplicationSupportDirectory()).path}/pending_uploads',
    ),
  );
});

/// Captures left over from a previous run (app closed, network lost...).
final pendingUploadsProvider =
    AsyncNotifierProvider<PendingUploads, List<PendingCapture>>(
      PendingUploads.new,
    );

class PendingUploads extends AsyncNotifier<List<PendingCapture>> {
  @override
  Future<List<PendingCapture>> build() =>
      ref.watch(pendingCaptureStoreProvider).list();

  /// Uploads every waiting capture with its original time and position.
  /// Returns the number stored; failures stay queued.
  Future<int> resumeAll() async {
    final store = ref.read(pendingCaptureStoreProvider);
    var done = 0;
    for (final c in await store.list()) {
      final bytes = await store.bytes(c.id);
      if (bytes == null) continue;
      try {
        await ref
            .read(mediaServiceProvider)
            .addToSession(
              siteId: c.siteId,
              sessionId: c.sessionId,
              bytes: bytes,
              contentType: c.contentType,
              capturedAt: c.capturedAt,
              position: c.position,
              captureSource: c.source,
            );
        await store.remove(c.id);
        done++;
      } on MediaRejectedException {
        await store.remove(c.id); // can never succeed
      } catch (_) {
        // keep for the next attempt
      }
    }
    ref.invalidateSelf();
    return done;
  }
}

final captureQueueProvider =
    NotifierProvider.family<CaptureQueue, List<CaptureItem>, SessionKey>(
      CaptureQueue.new,
    );

/// Uploads captured media one by one. Bytes stay in memory until the upload
/// succeeds so that a failed upload can be retried without losing evidence.
class CaptureQueue extends Notifier<List<CaptureItem>> {
  CaptureQueue(this.key);

  final SessionKey key;
  var _seq = 0;

  @override
  List<CaptureItem> build() => const [];

  int get doneCount =>
      state.where((i) => i.status == CaptureStatus.done).length;

  void _replace(CaptureItem item) =>
      state = [for (final i in state) i.id == item.id ? item : i];

  final Map<String, PendingCapture> _pending = {};

  /// Queues a capture. [capturedAt] is the moment the shutter was pressed.
  /// The GPS fix is taken now and stored with the capture, which is written
  /// to the pending store before any upload attempt.
  Future<void> submit({
    required Uint8List bytes,
    required String contentType,
    required DateTime capturedAt,
    CaptureSource source = CaptureSource.camera,
  }) async {
    final item = CaptureItem(
      id: 'cap-${DateTime.now().microsecondsSinceEpoch}-${_seq++}',
      contentType: contentType,
      bytes: bytes,
      capturedAt: capturedAt,
      source: source,
    );
    state = [...state, item];
    // Gallery imports: the phone's position now says nothing about where the
    // picture was taken, so none is recorded.
    final fix = source == CaptureSource.camera
        ? await ref
              .read(locationServiceProvider)
              .currentFix(timeout: const Duration(seconds: 5))
        : null;
    final pending = PendingCapture(
      id: item.id,
      siteId: key.siteId,
      sessionId: key.sessionId,
      contentType: contentType,
      capturedAt: capturedAt,
      source: source,
      position: fix?.position,
      locationFailure: fix?.failure,
    );
    _pending[item.id] = pending;
    final store = ref.read(pendingCaptureStoreProvider);
    try {
      await store.save(pending, bytes);
    } catch (_) {
      // Storage full / unavailable: still try the upload directly.
    }
    await _upload(item, pending);
  }

  Future<void> retry(String id) async {
    final item = state.firstWhere((i) => i.id == id);
    final pending = _pending[id];
    if (pending == null) return;
    final next = item.copyWith(status: CaptureStatus.uploading);
    _replace(next);
    await _upload(next, pending);
  }

  Future<void> _upload(CaptureItem item, PendingCapture p) async {
    final store = ref.read(pendingCaptureStoreProvider);
    try {
      await ref
          .read(mediaServiceProvider)
          .addToSession(
            siteId: p.siteId,
            sessionId: p.sessionId,
            bytes: item.bytes,
            contentType: p.contentType,
            capturedAt: p.capturedAt,
            position: p.position,
            captureSource: p.source,
          );
      await store.remove(item.id);
      _replace(
        item.copyWith(
          status: CaptureStatus.done,
          hasPosition: p.position != null,
          locationFailure: p.locationFailure,
        ),
      );
    } on MediaRejectedException catch (e) {
      await store.remove(item.id);
      _replace(item.copyWith(status: CaptureStatus.failed, error: e.reason));
    } catch (_) {
      _replace(
        item.copyWith(status: CaptureStatus.failed, error: 'upload_failed'),
      );
    }
  }
}
