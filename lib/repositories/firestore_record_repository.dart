import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:collection/collection.dart';

import '../models/audit_log.dart';
import '../models/record_meta.dart';
import 'record_repository.dart';

class FirestoreRecordRepository<T extends SiteRecord> implements RecordRepository<T> {
  FirestoreRecordRepository(this._db, this.codec, this._actor);

  final FirebaseFirestore _db;
  @override
  final RecordCodec<T> codec;
  final AuditActor? Function() _actor;

  static const _eq = DeepCollectionEquality();

  CollectionReference<Map<String, dynamic>> get _col => _db.collection(codec.collection);
  CollectionReference<Map<String, dynamic>> get _audit => _db.collection(auditCollection);

  AuditActor _requireActor() => _actor() ?? (throw const NotSignedInException());

  T _decode(DocumentSnapshot<Map<String, dynamic>> s) => codec.fromMap(s.id, s.data()!);

  @override
  Stream<List<T>> watchBySite(String siteId) {
    final query = codec.selfSited
        ? _col.where(FieldPath.documentId, isEqualTo: siteId)
        : _col.where('site_id', isEqualTo: siteId).orderBy('created_at', descending: true);
    return query.snapshots().map((q) => q.docs.map(_decode).toList(growable: false));
  }

  @override
  Stream<List<T>> watchAll({int limit = 500}) => _col
      .orderBy('created_at', descending: true)
      .limit(limit)
      .snapshots()
      .map((q) => q.docs.map(_decode).toList(growable: false));

  @override
  Future<T?> getById(String id) async {
    final s = await _col.doc(id).get();
    return s.exists ? _decode(s) : null;
  }

  Map<String, Object?> _auditFields(AuditLog log) =>
      {...log.toFields(), 'at': FieldValue.serverTimestamp()};

  @override
  Future<T> create(T draft) async {
    final errors = draft.validate();
    if (errors.isNotEmpty) throw RecordValidationException(errors);
    final actor = _requireActor();

    final doc = codec.selfSited && draft.meta.siteId.isNotEmpty
        ? _col.doc(draft.meta.siteId)
        : _col.doc();
    final siteId = codec.selfSited ? doc.id : draft.meta.siteId;
    if (siteId.isEmpty) throw const RecordValidationException(['site_required']);

    final audit = _audit.doc();
    final fields = draft.toFields();
    final batch = _db.batch()
      ..set(doc, {
        ...fields,
        'site_id': siteId,
        'created_by': actor.uid,
        'created_at': FieldValue.serverTimestamp(),
        'updated_by': actor.uid,
        'updated_at': FieldValue.serverTimestamp(),
        'last_audit_id': audit.id,
      })
      ..set(
        audit,
        _auditFields(AuditLog(
          id: audit.id,
          action: AuditAction.create,
          collection: codec.collection,
          documentId: doc.id,
          siteId: siteId,
          actorId: actor.uid,
          actorRole: actor.role,
          label: draft.auditLabel,
          changes: diffFields(const {}, fields, _eq.equals),
        )),
      );
    await batch.commit();
    return _decode(await doc.get());
  }

  @override
  Future<T> update(T record) async {
    final errors = record.validate();
    if (errors.isNotEmpty) throw RecordValidationException(errors);
    final actor = _requireActor();
    final doc = _col.doc(record.meta.id);
    final audit = _audit.doc();

    final changed = await _db.runTransaction<bool>((tx) async {
      final snap = await tx.get(doc);
      if (!snap.exists) throw RecordNotFoundException(codec.collection, record.meta.id);
      final current = snap.data()!;
      if (current['last_audit_id'] != record.meta.lastAuditId) {
        throw ConcurrentModificationException(codec.collection, record.meta.id);
      }
      final next = record.toFields();
      final changes = diffFields(current, next, _eq.equals);
      if (changes.isEmpty) return false;
      tx
        ..update(doc, {
          for (final k in changes.keys) k: next[k],
          'updated_by': actor.uid,
          'updated_at': FieldValue.serverTimestamp(),
          'last_audit_id': audit.id,
        })
        ..set(
          audit,
          _auditFields(AuditLog(
            id: audit.id,
            action: AuditAction.update,
            collection: codec.collection,
            documentId: doc.id,
            siteId: _siteOf(current),
            actorId: actor.uid,
            actorRole: actor.role,
            label: record.auditLabel,
            changes: changes,
          )),
        );
      return true;
    });
    if (!changed) return record;
    return _decode(await doc.get());
  }

  @override
  Future<void> delete(T record) async {
    final actor = _requireActor();
    final doc = _col.doc(record.meta.id);
    final audit = _audit.doc(deletionAuditId(codec.collection, record.meta.id));
    await _db.runTransaction<void>((tx) async {
      final snap = await tx.get(doc);
      if (!snap.exists) throw RecordNotFoundException(codec.collection, record.meta.id);
      final current = snap.data()!;
      tx
        ..delete(doc)
        ..set(
          audit,
          _auditFields(AuditLog(
            id: audit.id,
            action: AuditAction.delete,
            collection: codec.collection,
            documentId: doc.id,
            siteId: _siteOf(current),
            actorId: actor.uid,
            actorRole: actor.role,
            label: record.auditLabel,
            // Keep a full copy of what was deleted.
            changes: diffFields(current, const {}, _eq.equals),
          )),
        );
    });
  }
}


String _siteOf(Map<String, Object?> data) {
  final v = data['site_id'];
  return v is String ? v : '';
}
