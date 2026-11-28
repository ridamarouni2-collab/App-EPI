import '../models/ai_observation.dart';
import '../models/corrective_action.dart';
import '../models/inspection.dart';
import '../models/map_reference.dart';
import '../models/pipe_network.dart';
import '../models/pipe_segment.dart';
import '../models/record_meta.dart';
import '../models/report.dart';
import '../models/risk_zone.dart';
import '../models/scan_image.dart';
import '../models/scan_session.dart';
import '../models/site.dart';
import '../models/site_drawing.dart';

/// Who is performing a write; recorded in metadata and the audit trail.
class AuditActor {
  const AuditActor({required this.uid, required this.role});
  final String uid;

  /// Role wire value (e.g. `hse`).
  final String role;
}

class RecordValidationException implements Exception {
  const RecordValidationException(this.errors);
  final List<String> errors;
  @override
  String toString() => 'RecordValidationException($errors)';
}

class NotSignedInException implements Exception {
  const NotSignedInException();
}

class RecordNotFoundException implements Exception {
  const RecordNotFoundException(this.collection, this.id);
  final String collection;
  final String id;
  @override
  String toString() => 'RecordNotFoundException($collection/$id)';
}

/// Thrown when a record was modified by someone else since it was read.
class ConcurrentModificationException implements Exception {
  const ConcurrentModificationException(this.collection, this.id);
  final String collection;
  final String id;
}

/// How a model maps to its collection.
class RecordCodec<T extends SiteRecord> {
  const RecordCodec(this.collection, this.fromMap, {this.selfSited = false});

  final String collection;
  final T Function(String id, Map<String, Object?> data) fromMap;

  /// For `sites`: the document id *is* the site id.
  final bool selfSited;
}

abstract final class Codecs {
  static const sites = RecordCodec<Site>('sites', Site.fromMap, selfSited: true);
  static const scanSessions = RecordCodec<ScanSession>('scan_sessions', ScanSession.fromMap);
  static const scanImages = RecordCodec<ScanImage>('scan_images', ScanImage.fromMap);
  static const pipeNetworks = RecordCodec<PipeNetwork>('pipe_networks', PipeNetwork.fromMap);
  static const pipeSegments = RecordCodec<PipeSegment>('pipe_segments', PipeSegment.fromMap);
  static const riskZones = RecordCodec<RiskZone>('risk_zones', RiskZone.fromMap);
  static const inspections = RecordCodec<Inspection>('inspections', Inspection.fromMap);
  static const correctiveActions =
      RecordCodec<CorrectiveAction>('corrective_actions', CorrectiveAction.fromMap);
  static const reports = RecordCodec<Report>('reports', Report.fromMap);
  static const mapReferences = RecordCodec<MapReference>('map_references', MapReference.fromMap);
  static const siteDrawings = RecordCodec<SiteDrawing>('site_drawings', SiteDrawing.fromMap);
  static const aiObservations =
      RecordCodec<AiObservation>('ai_observations', AiObservation.fromMap);
}

const auditCollection = 'audit_logs';

/// Deterministic id of the audit entry that must accompany a deletion.
String deletionAuditId(String collection, String id) => 'delete_${collection}_$id';

/// CRUD for a site-scoped collection. Every write validates the record,
/// stamps metadata and writes an audit entry atomically.
abstract class RecordRepository<T extends SiteRecord> {
  RecordCodec<T> get codec;

  Stream<List<T>> watchBySite(String siteId);

  /// All records, newest first (used for small collections such as sites).
  Stream<List<T>> watchAll({int limit = 500});

  Future<T?> getById(String id);

  /// [draft.meta] must carry the site id; other meta fields are ignored.
  Future<T> create(T draft);

  /// Writes only changed fields. Throws [ConcurrentModificationException]
  /// when the stored record changed since [record] was read.
  Future<T> update(T record);

  Future<void> delete(T record);
}

/// Field-level diff used for audit entries.
Map<String, Map<String, Object?>> diffFields(
  Map<String, Object?> before,
  Map<String, Object?> after,
  bool Function(Object?, Object?) equals,
) {
  final keys = {...before.keys, ...after.keys}..removeAll(RecordMeta.fieldNames);
  return {
    for (final k in keys)
      if (!equals(before[k], after[k])) k: {'from': before[k], 'to': after[k]},
  };
}
