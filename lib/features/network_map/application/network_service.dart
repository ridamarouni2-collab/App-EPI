import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image/image.dart' as img;

import '../../../core/backend/repository_providers.dart';
import '../../../models/geo.dart';
import '../../../models/map_reference.dart';
import '../../../models/pipe_enums.dart';
import '../../../models/pipe_network.dart';
import '../../../models/pipe_segment.dart';
import '../../../models/record_meta.dart';
import '../../../models/site_drawing.dart';
import '../../../models/verification_status.dart';
import '../../../repositories/media_storage_repository.dart';
import '../../../repositories/record_repository.dart';

final siteNetworksProvider = StreamProvider.family<List<PipeNetwork>, String>(
  (ref, siteId) => ref.watch(pipeNetworksRepositoryProvider).watchBySite(siteId),
);
final siteSegmentsProvider = StreamProvider.family<List<PipeSegment>, String>(
  (ref, siteId) => ref.watch(pipeSegmentsRepositoryProvider).watchBySite(siteId),
);
final siteReferencesProvider = StreamProvider.family<List<MapReference>, String>(
  (ref, siteId) => ref.watch(mapReferencesRepositoryProvider).watchBySite(siteId),
);
final siteDrawingsProvider = StreamProvider.family<List<SiteDrawing>, String>(
  (ref, siteId) => ref.watch(siteDrawingsRepositoryProvider).watchBySite(siteId),
);

final networkServiceProvider = Provider<NetworkService>((ref) => NetworkService(
      networks: ref.watch(pipeNetworksRepositoryProvider),
      segments: ref.watch(pipeSegmentsRepositoryProvider),
      references: ref.watch(mapReferencesRepositoryProvider),
      drawings: ref.watch(siteDrawingsRepositoryProvider),
      storage: ref.watch(mediaStorageRepositoryProvider),
      actor: ref.watch(auditActorProvider),
    ));

/// Evidence actually shown for one run of a route.
class SegmentEvidence {
  const SegmentEvidence({required this.status, required this.source, this.record});
  final VerificationStatus status;
  final SourceType source;

  /// Segment record overriding the network default, if any.
  final PipeSegment? record;
}

class NetworkService {
  NetworkService({
    required this.networks,
    required this.segments,
    required this.references,
    required this.drawings,
    required this.storage,
    required this.actor,
  });

  final RecordRepository<PipeNetwork> networks;
  final RecordRepository<PipeSegment> segments;
  final RecordRepository<MapReference> references;
  final RecordRepository<SiteDrawing> drawings;
  final MediaStorageRepository storage;
  final AuditActor? Function() actor;

  Future<PipeNetwork> create(PipeNetwork draft) => networks.create(draft);

  Future<PipeNetwork> update(PipeNetwork network) => networks.update(network);

  Future<PipeNetwork> saveRoute(PipeNetwork network, List<RoutePoint> points) =>
      networks.update(network.copyWith(routeCoordinates: points));

  static bool _same(PipeSegment s, RoutePoint a, RoutePoint b) =>
      (s.startPoint == a && s.endPoint == b) || (s.startPoint == b && s.endPoint == a);

  /// Evidence of each run i (between vertices i and i+1).
  static List<SegmentEvidence> evidence(PipeNetwork n, List<PipeSegment> all) {
    final mine = all.where((s) => s.networkId == n.meta.id).toList();
    final pts = n.routeCoordinates;
    return [
      for (var i = 0; i + 1 < pts.length; i++)
        switch (mine.where((s) => _same(s, pts[i], pts[i + 1])).firstOrNull) {
          final PipeSegment s => SegmentEvidence(status: s.verificationStatus, source: s.sourceType, record: s),
          null => SegmentEvidence(status: n.verificationStatus, source: n.sourceType),
        },
    ];
  }

  /// Segment records no longer matching the current route (route redrawn).
  static List<PipeSegment> detached(PipeNetwork n, List<PipeSegment> all) {
    final pts = n.routeCoordinates;
    return all
        .where((s) => s.networkId == n.meta.id)
        .where((s) => ![for (var i = 0; i + 1 < pts.length; i++) _same(s, pts[i], pts[i + 1])].any((x) => x))
        .toList();
  }

  /// Records the evidence of run [index] of [network].
  Future<PipeSegment> setSegmentEvidence(
    PipeNetwork network,
    int index, {
    required SourceType sourceType,
    required VerificationStatus status,
    PipeSegment? existing,
    double? knownDepthMeters,
    String? depthReference,
    String? comments,
  }) {
    final pts = network.routeCoordinates;
    if (index < 0 || index + 1 >= pts.length) throw RangeError.index(index, pts, 'segment');
    if (existing != null) {
      return segments.update(existing.withEvidence(
        sourceType: sourceType,
        verificationStatus: status,
        knownDepthMeters: knownDepthMeters,
        depthReference: depthReference,
        comments: comments,
      ));
    }
    return segments.create(PipeSegment(
      meta: RecordMeta.draft(network.meta.siteId),
      networkId: network.meta.id,
      startPoint: pts[index],
      endPoint: pts[index + 1],
      coordinateSystem: network.coordinateSystem,
      material: network.material,
      diameterMm: network.diameterMm,
      sourceType: sourceType,
      verificationStatus: status,
      knownDepthMeters: knownDepthMeters,
      depthReference: depthReference,
      comments: comments,
    ));
  }

  Future<MapReference> addReference(String siteId, String name, RoutePoint point, {String? description}) =>
      references.create(MapReference(
        meta: RecordMeta.draft(siteId),
        name: name.trim(),
        point: point,
        description: (description == null || description.trim().isEmpty) ? null : description.trim(),
      ));

  /// Uploads a drawing image and records it (not yet calibrated).
  Future<SiteDrawing> importDrawing({
    required String siteId,
    required Uint8List bytes,
    required String contentType,
    required String name,
    String? drawingNumber,
    String? revision,
  }) async {
    final who = actor() ?? (throw const NotSignedInException());
    final decoded = img.decodeImage(bytes);
    if (decoded == null) throw const MediaRejectedException('unsupported_content_type');
    final id = randomId();
    final stored = await storage.uploadDrawing(
        siteId: siteId, drawingId: id, bytes: bytes, contentType: contentType, uploadedBy: who.uid);
    try {
      String? opt(String? v) => (v == null || v.trim().isEmpty) ? null : v.trim();
      return await drawings.create(SiteDrawing(
        meta: RecordMeta.draft(siteId),
        name: name.trim(),
        drawingNumber: opt(drawingNumber),
        revision: opt(revision),
        storagePath: stored.path,
        contentType: contentType,
        sha256: stored.sha256,
        widthPx: decoded.width,
        heightPx: decoded.height,
      ));
    } catch (_) {
      try {
        await storage.delete(stored.path);
      } catch (_) {}
      rethrow;
    }
  }

  Future<SiteDrawing> calibrate(SiteDrawing d, DrawingCalibration c) => drawings.update(d.withCalibration(c));
}
