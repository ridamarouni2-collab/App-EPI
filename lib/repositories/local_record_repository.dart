import 'dart:async';

import 'package:collection/collection.dart';

import '../models/audit_log.dart';
import '../models/record_meta.dart';
import 'record_repository.dart';

/// Audit entries kept in memory for demo mode.
class InMemoryAuditStore {
  final List<AuditLog> entries = [];
  final _changes = StreamController<void>.broadcast();
  Stream<void> get changes => _changes.stream;

  void add(AuditLog log) {
    entries.add(log);
    _changes.add(null);
  }
}

/// Demo-mode repository with the same semantics as the Firestore one
/// (validation, metadata, audit, optimistic concurrency). Data lives only
/// in memory and disappears when the app restarts.
class InMemoryRecordRepository<T extends SiteRecord> implements RecordRepository<T> {
  InMemoryRecordRepository(this.codec, this._actor, this._audit, {DateTime Function()? clock})
      : _clock = clock ?? DateTime.now;

  @override
  final RecordCodec<T> codec;
  final AuditActor? Function() _actor;
  final InMemoryAuditStore _audit;
  final DateTime Function() _clock;

  final Map<String, Map<String, Object?>> _docs = {};
  final _changes = StreamController<void>.broadcast();
  var _seq = 0;

  static const _eq = DeepCollectionEquality();

  String _newId(String prefix) => '$prefix-${_clock().microsecondsSinceEpoch}-${_seq++}';

  AuditActor _requireActor() => _actor() ?? (throw const NotSignedInException());

  T _decode(String id) => codec.fromMap(id, _docs[id]!);

  List<T> _sorted(Iterable<String> ids) => ids.map(_decode).toList()
    ..sort((a, b) => (b.meta.createdAt ?? DateTime(0)).compareTo(a.meta.createdAt ?? DateTime(0)));

  List<T> _forSite(String siteId) => _sorted(_docs.entries
      .where((e) => codec.selfSited ? e.key == siteId : e.value['site_id'] == siteId)
      .map((e) => e.key));

  @override
  Stream<List<T>> watchAll({int limit = 500}) async* {
    yield _sorted(_docs.keys).take(limit).toList();
    yield* _changes.stream.map((_) => _sorted(_docs.keys).take(limit).toList());
  }

  /// Demo bootstrap only: inserts a record without an audit entry.
  void seed(String id, Map<String, Object?> fields) {
    final now = _clock();
    _docs[id] = {
      ...fields,
      'site_id': codec.selfSited ? id : fields['site_id'],
      'created_by': 'demo-seed',
      'created_at': now,
      'updated_by': 'demo-seed',
      'updated_at': now,
      'last_audit_id': 'demo-seed',
    };
    _changes.add(null);
  }

  @override
  Stream<List<T>> watchBySite(String siteId) async* {
    yield _forSite(siteId);
    yield* _changes.stream.map((_) => _forSite(siteId));
  }

  @override
  Future<T?> getById(String id) async => _docs.containsKey(id) ? _decode(id) : null;

  void _log(AuditAction action, String docId, String siteId, AuditActor actor, String label,
      Map<String, Map<String, Object?>> changes, {String? id}) {
    _audit.add(AuditLog(
      id: id ?? _newId('audit'),
      action: action,
      collection: codec.collection,
      documentId: docId,
      siteId: siteId,
      actorId: actor.uid,
      actorRole: actor.role,
      label: label,
      at: _clock(),
      changes: changes,
    ));
  }

  @override
  Future<T> create(T draft) async {
    final errors = draft.validate();
    if (errors.isNotEmpty) throw RecordValidationException(errors);
    final actor = _requireActor();
    final id = codec.selfSited && draft.meta.siteId.isNotEmpty ? draft.meta.siteId : _newId(codec.collection);
    final siteId = codec.selfSited ? id : draft.meta.siteId;
    if (siteId.isEmpty) throw const RecordValidationException(['site_required']);
    final now = _clock();
    final fields = draft.toFields();
    final auditId = _newId('audit');
    _docs[id] = {
      ...fields,
      'site_id': siteId,
      'created_by': actor.uid,
      'created_at': now,
      'updated_by': actor.uid,
      'updated_at': now,
      'last_audit_id': auditId,
    };
    _log(AuditAction.create, id, siteId, actor, draft.auditLabel,
        diffFields(const {}, fields, _eq.equals), id: auditId);
    _changes.add(null);
    return _decode(id);
  }

  @override
  Future<T> update(T record) async {
    final errors = record.validate();
    if (errors.isNotEmpty) throw RecordValidationException(errors);
    final actor = _requireActor();
    final current = _docs[record.meta.id];
    if (current == null) throw RecordNotFoundException(codec.collection, record.meta.id);
    if (current['last_audit_id'] != record.meta.lastAuditId) {
      throw ConcurrentModificationException(codec.collection, record.meta.id);
    }
    final next = record.toFields();
    final changes = diffFields(current, next, _eq.equals);
    if (changes.isEmpty) return record;
    final auditId = _newId('audit');
    _docs[record.meta.id] = {
      ...current,
      for (final k in changes.keys) k: next[k],
      'updated_by': actor.uid,
      'updated_at': _clock(),
      'last_audit_id': auditId,
    };
    _log(AuditAction.update, record.meta.id, current['site_id']! as String, actor,
        record.auditLabel, changes, id: auditId);
    _changes.add(null);
    return _decode(record.meta.id);
  }

  @override
  Future<void> delete(T record) async {
    final actor = _requireActor();
    final current = _docs.remove(record.meta.id);
    if (current == null) throw RecordNotFoundException(codec.collection, record.meta.id);
    _log(AuditAction.delete, record.meta.id, current['site_id']! as String, actor,
        record.auditLabel, diffFields(current, const {}, _eq.equals),
        id: deletionAuditId(codec.collection, record.meta.id));
    _changes.add(null);
  }
}
