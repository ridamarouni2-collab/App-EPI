import 'firestore_fields.dart';

/// Envelope shared by every stored record: unique id, site reference and
/// creation / update traceability. Values are set by the repository layer,
/// never by the UI, and are enforced by Firestore security rules.
class RecordMeta {
  const RecordMeta({
    required this.id,
    required this.siteId,
    this.createdAt,
    this.createdBy = '',
    this.updatedAt,
    this.updatedBy = '',
    this.lastAuditId,
  });

  /// A not-yet-persisted record for [siteId].
  const RecordMeta.draft(this.siteId)
      : id = '',
        createdAt = null,
        createdBy = '',
        updatedAt = null,
        updatedBy = '',
        lastAuditId = null;

  final String id;
  final String siteId;
  final DateTime? createdAt;
  final String createdBy;
  final DateTime? updatedAt;
  final String updatedBy;

  /// Id of the audit-log entry written together with the last change.
  final String? lastAuditId;

  bool get isPersisted => id.isNotEmpty;

  static const fieldNames = {
    'site_id', 'created_at', 'created_by', 'updated_at', 'updated_by', 'last_audit_id',
  };

  factory RecordMeta.fromMap(String id, Map<String, Object?> m) => RecordMeta(
        id: id,
        siteId: Fields.string(m['site_id']),
        createdAt: Fields.date(m['created_at']),
        createdBy: Fields.string(m['created_by']),
        updatedAt: Fields.date(m['updated_at']),
        updatedBy: Fields.string(m['updated_by']),
        lastAuditId: Fields.stringOrNull(m['last_audit_id']),
      );

  RecordMeta copyWith({
    String? id,
    DateTime? createdAt,
    String? createdBy,
    DateTime? updatedAt,
    String? updatedBy,
    String? lastAuditId,
  }) =>
      RecordMeta(
        id: id ?? this.id,
        siteId: siteId,
        createdAt: createdAt ?? this.createdAt,
        createdBy: createdBy ?? this.createdBy,
        updatedAt: updatedAt ?? this.updatedAt,
        updatedBy: updatedBy ?? this.updatedBy,
        lastAuditId: lastAuditId ?? this.lastAuditId,
      );
}

/// A record stored in a site-scoped collection.
abstract class SiteRecord {
  RecordMeta get meta;

  /// Domain fields only (no meta), in Firestore wire format.
  Map<String, Object?> toFields();

  /// Business-rule violations; an empty list means the record is valid.
  List<String> validate() => const [];

  /// Short human-readable label used in the audit trail / activity feed.
  String get auditLabel;
}
