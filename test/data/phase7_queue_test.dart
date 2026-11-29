import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:underground_scan_ai/core/backend/repository_providers.dart';
import 'package:underground_scan_ai/core/services/location_service.dart';
import 'package:underground_scan_ai/features/scanner/application/capture_queue.dart';
import 'package:underground_scan_ai/models/scan_image.dart';
import 'package:underground_scan_ai/repositories/media_service.dart';
import 'package:underground_scan_ai/repositories/media_storage_repository.dart';
import 'package:underground_scan_ai/repositories/pending_capture_store.dart';

import 'phase3_logic_test.dart' show FakeLocation, FlakyStorage, container, gps;

Uint8List jpeg(int w, int h) {
  final im = img.Image(width: w, height: h);
  img.fill(im, color: img.ColorRgb8(120, 130, 140));
  return Uint8List.fromList(img.encodeJpg(im));
}

void main() {
  late Directory tmp;
  setUp(() => tmp = Directory.systemTemp.createTempSync('pending'));
  tearDown(() => tmp.deleteSync(recursive: true));

  test('file store round-trips and ignores corrupt entries', () async {
    final store = FilePendingCaptureStore(() async => tmp);
    final c = PendingCapture(
      id: 'cap-1',
      siteId: 's',
      sessionId: 'x',
      contentType: 'image/jpeg',
      capturedAt: DateTime(2026, 11, 28, 9, 15),
      source: CaptureSource.camera,
      position: gps,
    );
    await store.save(c, Uint8List.fromList([1, 2, 3]));
    File('${tmp.path}/broken.json').writeAsStringSync('{not json');
    final again = FilePendingCaptureStore(() async => tmp); // "app restart"
    final list = await again.list();
    expect(list.single.id, 'cap-1');
    expect(list.single.capturedAt, DateTime(2026, 11, 28, 9, 15));
    expect(list.single.position, gps);
    expect(await again.bytes('cap-1'), [1, 2, 3]);
    await again.remove('cap-1');
    expect(await again.list(), isEmpty);
  });

  test('a failed upload stays queued and is resumed later with its original time and position', () async {
    final store = FilePendingCaptureStore(() async => tmp);
    final storage = FlakyStorage(100); // network down
    final loc = FakeLocation(const LocationFix.success(gps));
    final q = await container(
      loc,
      storage: storage,
      extra: [pendingCaptureStoreProvider.overrideWithValue(store)],
    );
    final shot = DateTime(2026, 11, 28, 8, 0);
    const key = (siteId: 'site-1', sessionId: 'sess-1');
    await q
        .read(captureQueueProvider(key).notifier)
        .submit(
          bytes: jpeg(64, 48),
          contentType: 'image/jpeg',
          capturedAt: shot,
        );
    expect(
      q.read(captureQueueProvider(key)).single.status,
      CaptureStatus.failed,
    );
    expect(await store.list(), hasLength(1), reason: 'kept on disk');

    // Later (network back, phone moved): resume uses the stored data.
    storage.failures = 0;
    loc.fix = const LocationFix.failed(LocationFailure.timeout);
    final sent = await q.read(pendingUploadsProvider.notifier).resumeAll();
    expect(sent, 1);
    expect(await store.list(), isEmpty);
    final images = await q
        .read(scanImagesRepositoryProvider)
        .watchBySite('site-1')
        .first;
    expect(images.single.capturedAt, shot);
    expect(
      images.single.position,
      gps,
      reason: 'not the position at resume time',
    );
  });

  test(
    'successful capture leaves nothing pending; photos get a thumbnail',
    () async {
      final store = FilePendingCaptureStore(() async => tmp);
      final storage = InMemoryMediaStorageRepository();
      final q = await container(
        FakeLocation(const LocationFix.failed(LocationFailure.timeout)),
        storage: storage,
        extra: [pendingCaptureStoreProvider.overrideWithValue(store)],
      );
      const key = (siteId: 'site-1', sessionId: 'sess-1');
      await q
          .read(captureQueueProvider(key).notifier)
          .submit(
            bytes: jpeg(1600, 1200),
            contentType: 'image/jpeg',
            capturedAt: DateTime(2026),
          );
      expect(await store.list(), isEmpty);
      final image =
          (await q
                  .read(scanImagesRepositoryProvider)
                  .watchBySite('site-1')
                  .first)
              .single;
      expect(image.thumbnailPath, endsWith('_thumb.jpg'));
      final thumb = img.decodeImage(storage.objects[image.thumbnailPath]!)!;
      expect(thumb.width, 320);
      expect(
        image.sha256,
        sha256Hex(storage.objects[image.storagePath]!),
        reason: 'hash is of the original',
      );
    },
  );

  test('thumbnail helper', () {
    expect(makeThumbnail(Uint8List.fromList([0, 1, 2])), isNull);
    expect(img.decodeImage(makeThumbnail(jpeg(200, 900))!)!.height, 320);
    expect(
      img.decodeImage(makeThumbnail(jpeg(100, 80))!)!.width,
      100,
      reason: 'small images are not upscaled',
    );
  });
}
