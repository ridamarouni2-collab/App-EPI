import 'dart:typed_data';

import 'package:camera/camera.dart' show XFile;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:underground_scan_ai/core/backend/repository_providers.dart';
import 'package:underground_scan_ai/core/services/location_service.dart';
import 'package:underground_scan_ai/core/services/preferences_service.dart';
import 'package:underground_scan_ai/features/authentication/application/auth_providers.dart';
import 'package:underground_scan_ai/features/history/presentation/history_screen.dart';
import 'package:underground_scan_ai/features/scanner/application/capture_queue.dart';
import 'package:underground_scan_ai/features/scanner/application/scan_session_service.dart';
import 'package:underground_scan_ai/features/scanner/presentation/capture_screen.dart';
import 'package:underground_scan_ai/models/annotation.dart';
import 'package:underground_scan_ai/models/app_user.dart';
import 'package:underground_scan_ai/models/geo.dart';
import 'package:underground_scan_ai/models/record_meta.dart';
import 'package:underground_scan_ai/models/scan_image.dart';
import 'package:underground_scan_ai/models/scan_session.dart';
import 'package:underground_scan_ai/repositories/local_record_repository.dart';
import 'package:underground_scan_ai/repositories/media_storage_repository.dart';
import 'package:underground_scan_ai/repositories/record_repository.dart';

class FakeLocation implements LocationService {
  FakeLocation(this.fix);
  LocationFix fix;
  int calls = 0;
  @override
  Future<LocationFix> currentFix({
    Duration timeout = const Duration(seconds: 8),
  }) async {
    calls++;
    return fix;
  }
}

const gps = GeoPosition(latitude: 33.57, longitude: -7.59, accuracyMeters: 6);
const inspector = AppUser(
  id: 'u-1',
  email: 'i@x.co',
  displayName: 'Inès',
  role: UserRole.inspector,
);

/// Fails the first [failures] uploads, then delegates.
class FlakyStorage extends InMemoryMediaStorageRepository {
  FlakyStorage(this.failures);
  int failures;
  @override
  Future<StoredMedia> uploadScanMedia({
    required String siteId,
    required String sessionId,
    required String mediaId,
    required Uint8List bytes,
    required String contentType,
    required String uploadedBy,
  }) {
    if (failures-- > 0) throw StateError('network');
    return super.uploadScanMedia(
      siteId: siteId,
      sessionId: sessionId,
      mediaId: mediaId,
      bytes: bytes,
      contentType: contentType,
      uploadedBy: uploadedBy,
    );
  }
}

Future<ProviderContainer> container(
  FakeLocation loc, {
  MediaStorageRepository? storage,
  List<Override> extra = const [],
}) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final c = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      locationServiceProvider.overrideWithValue(loc),
      currentUserProvider.overrideWithBuild((ref, _) => inspector),
      auditActorProvider.overrideWithValue(
        () => const AuditActor(uid: 'u-1', role: 'inspector'),
      ),
      if (storage != null)
        mediaStorageRepositoryProvider.overrideWithValue(storage),
      ...extra,
    ],
  );
  addTearDown(c.dispose);
  return c;
}

final jpeg = Uint8List.fromList(List.generate(512, (i) => i % 251));

void main() {
  group('Annotation', () {
    test('round-trips inside a scan image and validates', () {
      final img = ScanImage(
        meta: const RecordMeta.draft('s'),
        sessionId: 'x',
        storagePath: 'p',
        contentType: 'image/jpeg',
        sizeBytes: 1,
        sha256: 'a' * 64,
        capturedAt: DateTime(2026),
        annotations: const [
          Annotation(
            kind: AnnotationKind.arrow,
            points: [NormPoint(0.1, 0.2), NormPoint(0.5, 0.6)],
            color: 0xFFD93636,
          ),
          Annotation(
            kind: AnnotationKind.label,
            points: [NormPoint(0.3, 0.3)],
            color: 0xFF20A66A,
            text: 'Regard',
          ),
        ],
      );
      expect(img.validate(), isEmpty);
      final back = ScanImage.fromMap('id', {...img.toFields(), 'site_id': 's'});
      expect(back.annotations, hasLength(2));
      expect(back.annotations[0].points[1], const NormPoint(0.5, 0.6));
      expect(back.annotations[1].text, 'Regard');
      expect(back.captureSource, CaptureSource.camera);
    });

    test(
      'rejects empty labels, malformed shapes and annotations on videos',
      () {
        expect(
          const Annotation(
            kind: AnnotationKind.label,
            points: [NormPoint(0, 0)],
            color: 0,
          ).validate(),
          contains('label_text_required'),
        );
        expect(
          const Annotation(
            kind: AnnotationKind.arrow,
            points: [NormPoint(0, 0)],
            color: 0,
          ).validate(),
          contains('arrow_needs_2_points'),
        );
        final video = ScanImage(
          meta: const RecordMeta.draft('s'),
          sessionId: 'x',
          storagePath: 'p',
          contentType: 'video/mp4',
          sizeBytes: 1,
          sha256: 'a' * 64,
          capturedAt: DateTime(2026),
          mediaType: MediaType.video,
          annotations: const [
            Annotation(
              kind: AnnotationKind.circle,
              points: [NormPoint(0, 0), NormPoint(1, 1)],
              color: 0,
            ),
          ],
        );
        expect(video.validate(), contains('annotations_only_on_photos'));
      },
    );

    test('long freehand strokes are simplified; coordinates are clamped', () {
      final pts = List.generate(2000, (i) => NormPoint(i / 2000, 0.5));
      final s = Annotation.simplify(pts);
      expect(s.length, Annotation.maxPointsPerStroke);
      expect(s.last, pts.last);
      expect(const NormPoint(1.7, -0.2).toMap(), {'x': 1.0, 'y': 0.0});
    });
  });

  group('HistoryFilter', () {
    final now = DateTime(2026, 11, 28, 12);
    ScanSession s(
      String ref, {
      bool open = true,
      int daysAgo = 0,
      String inspector = 'u-1',
      String? area,
    }) => ScanSession(
      meta: const RecordMeta.draft('site'),
      reference: ref,
      inspectorId: inspector,
      inspectorName: inspector == 'u-1' ? 'Inès' : 'Karim',
      startedAt: now.subtract(Duration(days: daysAgo)),
      status: open ? ScanSessionStatus.open : ScanSessionStatus.closed,
      areaDescription: area,
    );

    test('status, period, ownership and text search', () {
      final all = [
        s('SCAN-1', area: 'Entrepôt B'),
        s('SCAN-2', open: false, daysAgo: 10),
        s('SCAN-3', inspector: 'u-2', daysAgo: 40),
      ];
      List<String> run(HistoryFilter f) => all
          .where((x) => f.matches(x, userId: 'u-1', now: now))
          .map((x) => x.reference)
          .toList();
      expect(run(const HistoryFilter()), ['SCAN-1', 'SCAN-2', 'SCAN-3']);
      expect(run(const HistoryFilter(status: StatusFilter.closed)), ['SCAN-2']);
      expect(run(const HistoryFilter(period: PeriodFilter.days30)), [
        'SCAN-1',
        'SCAN-2',
      ]);
      expect(run(const HistoryFilter(period: PeriodFilter.days7)), ['SCAN-1']);
      expect(run(const HistoryFilter(mineOnly: true)), ['SCAN-1', 'SCAN-2']);
      expect(run(const HistoryFilter(query: 'entrep')), ['SCAN-1']);
      expect(run(const HistoryFilter(query: 'karim')), ['SCAN-3']);
    });
  });

  group('ScanSessionService', () {
    test(
      'creates an open session with GPS position and inspector name',
      () async {
        final c = await container(FakeLocation(const LocationFix.success(gps)));
        final (session, fix) = await c
            .read(scanSessionServiceProvider)
            .start(siteId: 'site-1', areaDescription: '  Atelier A ');
        expect(fix.hasPosition, isTrue);
        expect(session.position, gps);
        expect(session.isOpen, isTrue);
        expect(session.inspectorId, 'u-1');
        expect(session.inspectorName, 'Inès');
        expect(session.areaDescription, 'Atelier A');
        expect(session.reference, startsWith('SCAN-'));
      },
    );

    test(
      'without GPS the session has no position and the reason is reported',
      () async {
        final c = await container(
          FakeLocation(const LocationFix.failed(LocationFailure.timeout)),
        );
        final (session, fix) = await c
            .read(scanSessionServiceProvider)
            .start(siteId: 'site-1');
        expect(session.position, isNull, reason: 'never a guessed position');
        expect(fix.failure, LocationFailure.timeout);
      },
    );

    test('closing stamps the end time', () async {
      final c = await container(
        FakeLocation(const LocationFix.failed(LocationFailure.unavailable)),
      );
      final service = c.read(scanSessionServiceProvider);
      final (s, _) = await service.start(siteId: 'site-1');
      final closed = await service.close(s);
      expect(closed.isOpen, isFalse);
      expect(closed.endedAt, isNotNull);
    });

    test('reference format', () {
      expect(
        ScanSessionService.referenceFor(DateTime(2026, 3, 4, 5, 6, 7)),
        'SCAN-20260304-050607',
      );
    });
  });

  group('CaptureQueue', () {
    const key = (siteId: 'site-1', sessionId: 'sess-1');

    test('camera capture is uploaded with its position and recorded', () async {
      final loc = FakeLocation(const LocationFix.success(gps));
      final c = await container(loc);
      final at = DateTime(2026, 11, 28, 9, 15);
      await c
          .read(captureQueueProvider(key).notifier)
          .submit(bytes: jpeg, contentType: 'image/jpeg', capturedAt: at);
      final item = c.read(captureQueueProvider(key)).single;
      expect(item.status, CaptureStatus.done);
      expect(item.hasPosition, isTrue);
      final images = await c
          .read(scanImagesRepositoryProvider)
          .watchBySite('site-1')
          .first;
      expect(images.single.position, gps);
      expect(images.single.capturedAt, at);
      expect(images.single.sessionId, 'sess-1');
      expect(images.single.sha256, sha256Hex(jpeg));
      expect(images.single.captureSource, CaptureSource.camera);
    });

    test('gallery imports never get the current phone position', () async {
      final loc = FakeLocation(const LocationFix.success(gps));
      final c = await container(loc);
      await c
          .read(captureQueueProvider(key).notifier)
          .submit(
            bytes: jpeg,
            contentType: 'image/png',
            capturedAt: DateTime(2026),
            source: CaptureSource.gallery,
          );
      expect(loc.calls, 0);
      final img =
          (await c
                  .read(scanImagesRepositoryProvider)
                  .watchBySite('site-1')
                  .first)
              .single;
      expect(img.position, isNull);
      expect(img.captureSource, CaptureSource.gallery);
    });

    test(
      'a missing GPS fix is reported but does not block the upload',
      () async {
        final c = await container(
          FakeLocation(
            const LocationFix.failed(LocationFailure.permissionDenied),
          ),
        );
        await c
            .read(captureQueueProvider(key).notifier)
            .submit(
              bytes: jpeg,
              contentType: 'image/jpeg',
              capturedAt: DateTime(2026),
            );
        final item = c.read(captureQueueProvider(key)).single;
        expect(item.status, CaptureStatus.done);
        expect(item.locationFailure, LocationFailure.permissionDenied);
      },
    );

    test('rejected files fail with their reason and are not stored', () async {
      final c = await container(
        FakeLocation(const LocationFix.failed(LocationFailure.timeout)),
      );
      await c
          .read(captureQueueProvider(key).notifier)
          .submit(
            bytes: jpeg,
            contentType: 'application/zip',
            capturedAt: DateTime(2026),
          );
      final item = c.read(captureQueueProvider(key)).single;
      expect(item.status, CaptureStatus.failed);
      expect(item.error, 'unsupported_content_type');
      expect(
        await c.read(scanImagesRepositoryProvider).watchBySite('site-1').first,
        isEmpty,
      );
    });

    test('a failed upload keeps the bytes and succeeds on retry', () async {
      final storage = FlakyStorage(1);
      final c = await container(
        FakeLocation(const LocationFix.failed(LocationFailure.timeout)),
        storage: storage,
      );
      final q = c.read(captureQueueProvider(key).notifier);
      await q.submit(
        bytes: jpeg,
        contentType: 'image/jpeg',
        capturedAt: DateTime(2026),
      );
      var item = c.read(captureQueueProvider(key)).single;
      expect(item.status, CaptureStatus.failed);
      expect(item.error, 'upload_failed');
      await q.retry(item.id);
      item = c.read(captureQueueProvider(key)).single;
      expect(item.status, CaptureStatus.done);
      expect(storage.objects, hasLength(1));
    });
  });

  test('content type is inferred from MIME or extension', () {
    expect(contentTypeFor(XFile('a/b/IMG_1.JPG')), 'image/jpeg');
    expect(contentTypeFor(XFile('v.mov')), 'video/quicktime');
    expect(contentTypeFor(XFile('v.bin', mimeType: 'video/mp4')), 'video/mp4');
    expect(contentTypeFor(XFile('doc.pdf')), isNull);
  });

  test('content type is detected from file signatures', () {
    Uint8List b(List<int> x) =>
        Uint8List.fromList([...x, ...List.filled(16, 0)]);
    expect(MediaPolicy.sniff(b([0xFF, 0xD8, 0xFF, 0xE0])), 'image/jpeg');
    expect(
      MediaPolicy.sniff(b([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])),
      'image/png',
    );
    expect(MediaPolicy.sniff(b([0x1A, 0x45, 0xDF, 0xA3])), 'video/webm');
    expect(
      MediaPolicy.sniff(b([0, 0, 0, 24, ...'ftypheic'.codeUnits])),
      'image/heic',
    );
    expect(
      MediaPolicy.sniff(b([0, 0, 0, 20, ...'ftypqt  '.codeUnits])),
      'video/quicktime',
    );
    expect(
      MediaPolicy.sniff(b([0, 0, 0, 20, ...'ftypisom'.codeUnits])),
      'video/mp4',
    );
    expect(MediaPolicy.sniff(b('%PDF-1.7'.codeUnits)), isNull);
    expect(MediaPolicy.sniff(Uint8List(2)), isNull);
  });

  test('in-memory demo store is the one used in demo mode', () async {
    final c = await container(
      FakeLocation(const LocationFix.failed(LocationFailure.timeout)),
    );
    expect(
      c.read(scanSessionsRepositoryProvider),
      isA<InMemoryRecordRepository<ScanSession>>(),
    );
  });
}
