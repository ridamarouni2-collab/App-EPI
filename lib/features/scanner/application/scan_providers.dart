import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/backend/repository_providers.dart';
import '../../../models/scan_image.dart';
import '../../../models/scan_session.dart';

final siteSessionsProvider = StreamProvider.family<List<ScanSession>, String>(
  (ref, siteId) => ref.watch(scanSessionsRepositoryProvider).watchBySite(siteId),
);

final siteImagesProvider = StreamProvider.family<List<ScanImage>, String>(
  (ref, siteId) => ref.watch(scanImagesRepositoryProvider).watchBySite(siteId),
);

typedef SessionKey = ({String siteId, String sessionId});

final sessionProvider = Provider.family<AsyncValue<ScanSession?>, SessionKey>((ref, key) =>
    ref.watch(siteSessionsProvider(key.siteId)).whenData(
        (list) => list.where((s) => s.meta.id == key.sessionId).firstOrNull));

/// Media of one session, oldest first (capture order).
final sessionImagesProvider = Provider.family<AsyncValue<List<ScanImage>>, SessionKey>(
  (ref, key) => ref.watch(siteImagesProvider(key.siteId)).whenData((list) =>
      list.where((i) => i.sessionId == key.sessionId).toList()
        ..sort((a, b) => a.capturedAt.compareTo(b.capturedAt))),
);

/// Original media bytes, cached while in use.
final mediaBytesProvider = FutureProvider.family((ref, String storagePath) =>
    ref.watch(mediaStorageRepositoryProvider).download(storagePath));
