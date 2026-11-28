import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/authentication/application/auth_providers.dart';
import '../../models/ai_observation.dart';
import '../../models/corrective_action.dart';
import '../../models/firestore_fields.dart';
import '../../models/inspection.dart';
import '../../models/map_reference.dart';
import '../../models/pipe_network.dart';
import '../../models/pipe_segment.dart';
import '../../models/record_meta.dart';
import '../../models/report.dart';
import '../../models/risk_zone.dart';
import '../../models/scan_image.dart';
import '../../models/scan_session.dart';
import '../../models/site.dart';
import '../../models/site_drawing.dart';
import '../../repositories/firestore_record_repository.dart';
import '../../repositories/local_record_repository.dart';
import '../../repositories/media_service.dart';
import '../../repositories/media_storage_repository.dart';
import '../../repositories/record_repository.dart';
import '../../repositories/user_admin_repository.dart';
import '../demo/demo_data.dart';
import '../services/location_service.dart';
import 'backend.dart';

/// The signed-in user as an audit actor, read at write time.
final auditActorProvider = Provider<AuditActor? Function()>((ref) {
  return () {
    final user = ref.read(currentUserProvider);
    return user == null ? null : AuditActor(uid: user.id, role: Fields.enumWire(user.role));
  };
});

final inMemoryAuditStoreProvider = Provider<InMemoryAuditStore>((ref) => InMemoryAuditStore());

RecordRepository<T> _repository<T extends SiteRecord>(Ref ref, RecordCodec<T> codec) {
  final actor = ref.watch(auditActorProvider);
  return ref.watch(backendProvider).isFirebase
      ? FirestoreRecordRepository<T>(ref.watch(firestoreProvider), codec, actor)
      : InMemoryRecordRepository<T>(codec, actor, ref.watch(inMemoryAuditStoreProvider));
}

final sitesRepositoryProvider = Provider<RecordRepository<Site>>((ref) {
  final repo = _repository(ref, Codecs.sites);
  // Demo mode starts with one clearly-labelled sandbox site so every role
  // can try the scanner. Nothing is sent anywhere.
  if (repo is InMemoryRecordRepository<Site>) {
    repo.seed(DemoData.siteId, DemoData.siteFields);
  }
  return repo;
});
final scanSessionsRepositoryProvider =
    Provider<RecordRepository<ScanSession>>((ref) => _repository(ref, Codecs.scanSessions));
final scanImagesRepositoryProvider =
    Provider<RecordRepository<ScanImage>>((ref) => _repository(ref, Codecs.scanImages));
final pipeNetworksRepositoryProvider =
    Provider<RecordRepository<PipeNetwork>>((ref) => _repository(ref, Codecs.pipeNetworks));
final pipeSegmentsRepositoryProvider =
    Provider<RecordRepository<PipeSegment>>((ref) => _repository(ref, Codecs.pipeSegments));
final riskZonesRepositoryProvider =
    Provider<RecordRepository<RiskZone>>((ref) => _repository(ref, Codecs.riskZones));
final inspectionsRepositoryProvider =
    Provider<RecordRepository<Inspection>>((ref) => _repository(ref, Codecs.inspections));
final correctiveActionsRepositoryProvider = Provider<RecordRepository<CorrectiveAction>>(
    (ref) => _repository(ref, Codecs.correctiveActions));
final reportsRepositoryProvider =
    Provider<RecordRepository<Report>>((ref) => _repository(ref, Codecs.reports));

final mapReferencesRepositoryProvider =
    Provider<RecordRepository<MapReference>>((ref) => _repository(ref, Codecs.mapReferences));
final siteDrawingsRepositoryProvider =
    Provider<RecordRepository<SiteDrawing>>((ref) => _repository(ref, Codecs.siteDrawings));

final aiObservationsRepositoryProvider =
    Provider<RecordRepository<AiObservation>>((ref) => _repository(ref, Codecs.aiObservations));

final mediaStorageRepositoryProvider = Provider<MediaStorageRepository>((ref) =>
    ref.watch(backendProvider).isFirebase
        ? FirebaseMediaStorageRepository(ref.watch(firebaseStorageProvider))
        : InMemoryMediaStorageRepository());

final locationServiceProvider =
    Provider<LocationService>((ref) => const GeolocatorLocationService());

final mediaServiceProvider = Provider<MediaService>((ref) => MediaService(
      ref.watch(mediaStorageRepositoryProvider),
      ref.watch(scanImagesRepositoryProvider),
      ref.watch(auditActorProvider),
    ));

final userAdminRepositoryProvider = Provider<UserAdminRepository>((ref) =>
    ref.watch(backendProvider).isFirebase
        ? FirebaseUserAdminRepository(
            ref.watch(firestoreProvider), () => ref.read(firebaseFunctionsProvider))
        : const DemoUserAdminRepository());
