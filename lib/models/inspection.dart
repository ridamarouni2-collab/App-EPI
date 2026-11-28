import 'firestore_fields.dart';
import 'record_meta.dart';

enum InspectionStatus { draft, inProgress, completed, validated }

class Inspection implements SiteRecord {
  const Inspection({
    required this.meta,
    required this.reference,
    required this.inspectorId,
    required this.inspectionDate,
    this.status = InspectionStatus.draft,
    this.scope,
    this.scanSessionIds = const [],
    this.comments,
  });

  @override
  final RecordMeta meta;
  final String reference;
  final String inspectorId;
  final DateTime inspectionDate;
  final InspectionStatus status;
  final String? scope;
  final List<String> scanSessionIds;
  final String? comments;

  @override
  String get auditLabel => reference;

  @override
  List<String> validate() => [
        if (reference.trim().isEmpty) 'reference_required',
        if (inspectorId.isEmpty) 'inspector_required',
      ];

  @override
  Map<String, Object?> toFields() => {
        'reference': reference,
        'inspector_id': inspectorId,
        'inspection_date': Fields.timestamp(inspectionDate),
        'status': Fields.enumWire(status),
        'scope': scope,
        'scan_session_ids': scanSessionIds,
        'comments': comments,
      };

  factory Inspection.fromMap(String id, Map<String, Object?> m) => Inspection(
        meta: RecordMeta.fromMap(id, m),
        reference: Fields.string(m['reference']),
        inspectorId: Fields.string(m['inspector_id']),
        inspectionDate:
            Fields.date(m['inspection_date']) ?? DateTime.fromMillisecondsSinceEpoch(0),
        status: Fields.enumFrom(InspectionStatus.values, m['status'], InspectionStatus.draft),
        scope: Fields.stringOrNull(m['scope']),
        scanSessionIds: Fields.strings(m['scan_session_ids']),
        comments: Fields.stringOrNull(m['comments']),
      );
}
