import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:underground_scan_ai/models/audit_log.dart';
import 'package:underground_scan_ai/models/pipe_enums.dart';
import 'package:underground_scan_ai/models/pipe_network.dart';
import 'package:underground_scan_ai/models/record_meta.dart';
import 'package:underground_scan_ai/models/site.dart';
import 'package:underground_scan_ai/models/verification_status.dart';
import 'package:underground_scan_ai/repositories/firestore_record_repository.dart';
import 'package:underground_scan_ai/repositories/local_record_repository.dart';
import 'package:underground_scan_ai/repositories/record_repository.dart';

/// Gives a repository for a codec plus a way to read the audit trail.
abstract class Harness {
  RecordRepository<T> repo<T extends SiteRecord>(RecordCodec<T> codec);
  Future<List<AuditLog>> auditLogs();
  AuditActor? actor = const AuditActor(uid: 'u-1', role: 'maintenance');
}

class FirestoreHarness extends Harness {
  final db = FakeFirebaseFirestore();
  @override
  RecordRepository<T> repo<T extends SiteRecord>(RecordCodec<T> c) =>
      FirestoreRecordRepository<T>(db, c, () => actor);
  @override
  Future<List<AuditLog>> auditLogs() async =>
      (await db.collection(auditCollection).get()).docs.map((d) => AuditLog.fromMap(d.id, d.data())).toList();
}

class MemoryHarness extends Harness {
  final store = InMemoryAuditStore();
  @override
  RecordRepository<T> repo<T extends SiteRecord>(RecordCodec<T> c) =>
      InMemoryRecordRepository<T>(c, () => actor, store);
  @override
  Future<List<AuditLog>> auditLogs() async => store.entries;
}

PipeNetwork draft() => const PipeNetwork(
      meta: RecordMeta.draft('site-1'),
      pipeId: 'EF-01',
      material: PipeMaterial.pvc,
      sourceType: SourceType.visualObservation,
      verificationStatus: VerificationStatus.suspected,
    );

void contract(String name, Harness Function() make) {
  group('RecordRepository contract — $name', () {
    late Harness h;
    late RecordRepository<PipeNetwork> repo;
    setUp(() {
      h = make();
      repo = h.repo(Codecs.pipeNetworks);
    });

    test('create stamps metadata and writes a linked audit entry', () async {
      final saved = await repo.create(draft());
      expect(saved.meta.id, isNotEmpty);
      expect(saved.meta.siteId, 'site-1');
      expect(saved.meta.createdBy, 'u-1');
      expect(saved.meta.updatedBy, 'u-1');
      expect(saved.meta.lastAuditId, isNotNull);

      final logs = await h.auditLogs();
      expect(logs, hasLength(1));
      final log = logs.single;
      expect(log.id, saved.meta.lastAuditId);
      expect(log.action, AuditAction.create);
      expect(log.collection, 'pipe_networks');
      expect(log.documentId, saved.meta.id);
      expect(log.actorId, 'u-1');
      expect(log.actorRole, 'maintenance');
      expect(log.changes['pipe_id'], {'from': null, 'to': 'EF-01'});
    });

    test('update writes only real changes, with from/to values', () async {
      final saved = await repo.create(draft());
      final updated = await repo.update(saved.copyWith(
        verificationStatus: VerificationStatus.physicallyVerified,
        sourceType: SourceType.fieldVerification,
      ));
      expect(updated.verificationStatus, VerificationStatus.physicallyVerified);
      expect(updated.meta.lastAuditId, isNot(saved.meta.lastAuditId));
      expect(updated.meta.createdBy, 'u-1');

      final log = (await h.auditLogs()).firstWhere((l) => l.action == AuditAction.update);
      expect(log.changes.keys, unorderedEquals(['verification_status', 'source_type']));
      expect(log.changes['verification_status'], {'from': 'suspected', 'to': 'physically_verified'});
    });

    test('a no-op update writes no audit entry', () async {
      final saved = await repo.create(draft());
      await repo.update(saved);
      expect(await h.auditLogs(), hasLength(1));
    });

    test('stale updates are rejected (optimistic concurrency)', () async {
      final saved = await repo.create(draft());
      await repo.update(saved.copyWith(comments: 'first'));
      expect(() => repo.update(saved.copyWith(comments: 'second, from stale copy')),
          throwsA(isA<ConcurrentModificationException>()));
    });

    test('invalid records are never written', () async {
      final bad = draft().copyWith(knownDepthMeters: 2, depthReference: 'guess');
      await expectLater(repo.create(bad), throwsA(isA<RecordValidationException>()));
      expect(await h.auditLogs(), isEmpty);
      final aiConfirmed = draft().copyWith(
          sourceType: SourceType.aiHypothesis, verificationStatus: VerificationStatus.physicallyVerified);
      await expectLater(repo.create(aiConfirmed), throwsA(isA<RecordValidationException>()));
    });

    test('writes require a signed-in actor', () async {
      h.actor = null;
      await expectLater(repo.create(draft()), throwsA(isA<NotSignedInException>()));
    });

    test('delete leaves a deterministic audit entry with the deleted content', () async {
      final saved = await repo.create(draft());
      await repo.delete(saved);
      expect(await repo.getById(saved.meta.id), isNull);
      final log = (await h.auditLogs()).firstWhere((l) => l.action == AuditAction.delete);
      expect(log.id, deletionAuditId('pipe_networks', saved.meta.id));
      expect(log.changes['pipe_id'], {'from': 'EF-01', 'to': null});
    });

    test('watchBySite only returns that site', () async {
      await repo.create(draft());
      await repo.create(const PipeNetwork(
        meta: RecordMeta.draft('site-2'),
        pipeId: 'OTHER',
        material: PipeMaterial.ppr,
        sourceType: SourceType.visualObservation,
        verificationStatus: VerificationStatus.suspected,
      ));
      final list = await repo.watchBySite('site-1').first;
      expect(list.map((n) => n.pipeId), ['EF-01']);
    });

    test('sites use their own id as site_id', () async {
      final sites = h.repo(Codecs.sites);
      final site = await sites.create(const Site(
          meta: RecordMeta.draft(''), name: 'Usine Nord', companyName: 'ACME'));
      expect(site.meta.siteId, site.meta.id);
      expect((await sites.watchBySite(site.meta.id).first).single.name, 'Usine Nord');
    });
  });
}

void main() {
  contract('Firestore', FirestoreHarness.new);
  contract('in-memory (demo)', MemoryHarness.new);
}
