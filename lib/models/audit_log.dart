import 'firestore_fields.dart';

enum AuditAction { create, update, delete, roleChange, accountStatusChange }

/// Immutable trace of a change. Written in the same atomic batch as the
/// change itself; Firestore rules refuse writes without one, and audit
/// entries can never be updated or deleted by clients.
class AuditLog {
  const AuditLog({
    required this.id,
    required this.action,
    required this.collection,
    required this.documentId,
    required this.siteId,
    required this.actorId,
    required this.actorRole,
    required this.label,
    this.at,
    this.changes = const {},
  });

  final String id;
  final AuditAction action;
  final String collection;
  final String documentId;
  final String siteId;
  final String actorId;
  final String actorRole;
  final String label;
  final DateTime? at;

  /// field → {from, to}. Only fields that actually changed.
  final Map<String, Map<String, Object?>> changes;

  Map<String, Object?> toFields() => {
        'action': Fields.enumWire(action),
        'collection': collection,
        'document_id': documentId,
        'site_id': siteId,
        'actor_id': actorId,
        'actor_role': actorRole,
        'label': label,
        'changes': changes,
      };

  factory AuditLog.fromMap(String id, Map<String, Object?> m) => AuditLog(
        id: id,
        action: Fields.enumFrom(AuditAction.values, m['action'], AuditAction.update),
        collection: Fields.string(m['collection']),
        documentId: Fields.string(m['document_id']),
        siteId: Fields.string(m['site_id']),
        actorId: Fields.string(m['actor_id']),
        actorRole: Fields.string(m['actor_role']),
        label: Fields.string(m['label']),
        at: Fields.date(m['at']),
        changes: Fields.map(m['changes']).map((k, v) => MapEntry(k, Fields.map(v))),
      );
}
