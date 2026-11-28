import 'firestore_fields.dart';
import 'record_meta.dart';

enum ActionStatus { open, inProgress, done, validated, cancelled }

class CorrectiveAction implements SiteRecord {
  const CorrectiveAction({
    required this.meta,
    required this.title,
    required this.responsibleName,
    required this.deadline,
    this.description,
    this.responsibleUid,
    this.status = ActionStatus.open,
    this.riskZoneId,
    this.inspectionId,
    this.validationComment,
    this.validatedBy,
  });

  @override
  final RecordMeta meta;
  final String title;
  final String? description;
  final String responsibleName;

  /// App user responsible, when they have an account.
  final String? responsibleUid;
  final DateTime deadline;
  final ActionStatus status;
  final String? riskZoneId;
  final String? inspectionId;
  final String? validationComment;
  final String? validatedBy;

  @override
  String get auditLabel => title;

  @override
  List<String> validate() => [
        if (title.trim().isEmpty) 'title_required',
        if (responsibleName.trim().isEmpty) 'responsible_required',
        if (status == ActionStatus.validated && (validatedBy ?? '').isEmpty)
          'validation_requires_validator',
      ];

  @override
  Map<String, Object?> toFields() => {
        'title': title,
        'description': description,
        'responsible_name': responsibleName,
        'responsible_uid': responsibleUid,
        'deadline': Fields.timestamp(deadline),
        'status': Fields.enumWire(status),
        'risk_zone_id': riskZoneId,
        'inspection_id': inspectionId,
        'validation_comment': validationComment,
        'validated_by': validatedBy,
      };

  factory CorrectiveAction.fromMap(String id, Map<String, Object?> m) => CorrectiveAction(
        meta: RecordMeta.fromMap(id, m),
        title: Fields.string(m['title']),
        description: Fields.stringOrNull(m['description']),
        responsibleName: Fields.string(m['responsible_name']),
        responsibleUid: Fields.stringOrNull(m['responsible_uid']),
        deadline: Fields.date(m['deadline']) ?? DateTime.fromMillisecondsSinceEpoch(0),
        status: Fields.enumFrom(ActionStatus.values, m['status'], ActionStatus.open),
        riskZoneId: Fields.stringOrNull(m['risk_zone_id']),
        inspectionId: Fields.stringOrNull(m['inspection_id']),
        validationComment: Fields.stringOrNull(m['validation_comment']),
        validatedBy: Fields.stringOrNull(m['validated_by']),
      );
}
