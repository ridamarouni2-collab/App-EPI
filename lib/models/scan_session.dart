import 'firestore_fields.dart';
import 'geo.dart';
import 'record_meta.dart';

enum ScanSessionStatus { open, closed }

/// A field investigation session grouping captured photos / videos.
class ScanSession implements SiteRecord {
  const ScanSession({
    required this.meta,
    required this.reference,
    required this.inspectorId,
    required this.startedAt,
    this.inspectorName = '',
    this.status = ScanSessionStatus.open,
    this.endedAt,
    this.areaDescription,
    this.position,
    this.notes,
    this.inspectionId,
  });

  @override
  final RecordMeta meta;
  final String reference;
  final String inspectorId;

  /// Display name at creation time (other users' profiles are not readable).
  final String inspectorName;
  final DateTime startedAt;
  final ScanSessionStatus status;
  final DateTime? endedAt;

  /// Free text location inside the plant (e.g. "Warehouse B, bay 3").
  final String? areaDescription;
  final GeoPosition? position;
  final String? notes;
  final String? inspectionId;

  @override
  String get auditLabel => reference;

  @override
  List<String> validate() => [
        if (reference.trim().isEmpty) 'reference_required',
        if (inspectorId.isEmpty) 'inspector_required',
        if (endedAt != null && endedAt!.isBefore(startedAt)) 'ended_before_started',
      ];

  @override
  Map<String, Object?> toFields() => {
        'reference': reference,
        'inspector_id': inspectorId,
        'inspector_name': inspectorName,
        'started_at': Fields.timestamp(startedAt),
        'status': Fields.enumWire(status),
        'ended_at': Fields.timestamp(endedAt),
        'area_description': areaDescription,
        'position': position?.toMap(),
        'notes': notes,
        'inspection_id': inspectionId,
      };

  factory ScanSession.fromMap(String id, Map<String, Object?> m) => ScanSession(
        meta: RecordMeta.fromMap(id, m),
        reference: Fields.string(m['reference']),
        inspectorId: Fields.string(m['inspector_id']),
        inspectorName: Fields.string(m['inspector_name']),
        startedAt: Fields.date(m['started_at']) ?? DateTime.fromMillisecondsSinceEpoch(0),
        status: Fields.enumFrom(ScanSessionStatus.values, m['status'], ScanSessionStatus.open),
        endedAt: Fields.date(m['ended_at']),
        areaDescription: Fields.stringOrNull(m['area_description']),
        position: GeoPosition.fromMap(m['position']),
        notes: Fields.stringOrNull(m['notes']),
        inspectionId: Fields.stringOrNull(m['inspection_id']),
      );

  bool get isOpen => status == ScanSessionStatus.open;

  ScanSession copyWith({
    RecordMeta? meta,
    ScanSessionStatus? status,
    DateTime? endedAt,
    String? notes,
    String? areaDescription,
  }) =>
      ScanSession(
        meta: meta ?? this.meta,
        reference: reference,
        inspectorId: inspectorId,
        inspectorName: inspectorName,
        startedAt: startedAt,
        status: status ?? this.status,
        endedAt: endedAt ?? this.endedAt,
        areaDescription: areaDescription ?? this.areaDescription,
        position: position,
        notes: notes ?? this.notes,
        inspectionId: inspectionId,
      );
}
