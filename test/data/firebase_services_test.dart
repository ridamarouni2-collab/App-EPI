import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:firebase_storage_mocks/firebase_storage_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mock_exceptions/mock_exceptions.dart';
import 'package:underground_scan_ai/models/app_user.dart';
import 'package:underground_scan_ai/models/scan_image.dart';
import 'package:underground_scan_ai/repositories/auth_repository.dart';
import 'package:underground_scan_ai/repositories/firebase_auth_repository.dart';
import 'package:underground_scan_ai/repositories/firestore_dashboard_repository.dart';
import 'package:underground_scan_ai/repositories/firestore_record_repository.dart';
import 'package:underground_scan_ai/repositories/local_record_repository.dart';
import 'package:underground_scan_ai/repositories/media_service.dart';
import 'package:underground_scan_ai/repositories/media_storage_repository.dart';
import 'package:underground_scan_ai/repositories/record_repository.dart';

MockUser user({Map<String, dynamic>? claims}) => MockUser(
      uid: 'uid-1',
      email: 'hse@acme.com',
      displayName: 'Firebase Name',
      customClaim: claims ?? {},
    );

void main() {
  group('FirebaseAuthRepository', () {
    test('role comes from the custom claim; display name from the profile', () async {
      final db = FakeFirebaseFirestore();
      await db.collection('users').doc('uid-1').set({'display_name': 'Leila HSE'});
      final repo = FirebaseAuthRepository(MockFirebaseAuth(mockUser: user(claims: {'role': 'hse'})), db);
      final u = await repo.signInWithEmail(email: 'hse@acme.com', password: 'whatever1');
      expect(u.role, UserRole.hse);
      expect(u.displayName, 'Leila HSE');
      expect(u.isDemo, isFalse);
      expect(repo.currentUser?.id, 'uid-1');
      expect(repo.isDemo, isFalse);
    });

    test('accounts without a role are pending activation and signed out', () async {
      final auth = MockFirebaseAuth(mockUser: user());
      final repo = FirebaseAuthRepository(auth, FakeFirebaseFirestore());
      await expectLater(
        repo.signInWithEmail(email: 'hse@acme.com', password: 'whatever1'),
        throwsA(isA<AuthException>()
            .having((e) => e.code, 'code', AuthErrorCode.accountNotActivated)),
      );
      expect(auth.currentUser, isNull);
      expect(repo.currentUser, isNull);
    });

    test('an unknown role claim is not accepted', () {
      expect(FirebaseAuthRepository.roleFromClaims({'role': 'superuser'}), isNull);
      expect(FirebaseAuthRepository.roleFromClaims({'role': 'administrator'}), UserRole.administrator);
    });

    test('Firebase errors map to app error codes', () async {
      final auth = MockFirebaseAuth(mockUser: user(claims: {'role': 'hse'}));
      whenCalling(Invocation.method(#signInWithEmailAndPassword, null))
          .on(auth)
          .thenThrow(fb.FirebaseAuthException(code: 'user-disabled'));
      final repo = FirebaseAuthRepository(auth, FakeFirebaseFirestore());
      await expectLater(
        repo.signInWithEmail(email: 'a@b.co', password: 'x' * 8),
        throwsA(isA<AuthException>().having((e) => e.code, 'code', AuthErrorCode.accountDisabled)),
      );
      expect(FirebaseAuthRepository.mapError(fb.FirebaseAuthException(code: 'invalid-credential')),
          AuthErrorCode.invalidCredentials);
      expect(FirebaseAuthRepository.mapError(fb.FirebaseAuthException(code: 'too-many-requests')),
          AuthErrorCode.tooManyRequests);
    });

    test('password reset does not reveal whether an account exists', () async {
      final auth = MockFirebaseAuth();
      whenCalling(Invocation.method(#sendPasswordResetEmail, null))
          .on(auth)
          .thenThrow(fb.FirebaseAuthException(code: 'user-not-found'));
      final repo = FirebaseAuthRepository(auth, FakeFirebaseFirestore());
      await expectLater(repo.sendPasswordResetEmail('nobody@acme.com'), completes);
    });

    test('restores an existing session with a valid role', () async {
      final repo = FirebaseAuthRepository(
          MockFirebaseAuth(signedIn: true, mockUser: user(claims: {'role': 'inspector'})),
          FakeFirebaseFirestore());
      await repo.restoreSession();
      expect(repo.currentUser?.role, UserRole.inspector);
    });
  });

  group('FirestoreDashboardRepository', () {
    test('counts real records and builds the activity feed from the audit trail', () async {
      final db = FakeFirebaseFirestore();
      await db.collection('sites').doc('s1').set({'name': 'Usine Nord'});
      await db.collection('inspections').add({'site_id': 's1'});
      await db.collection('scan_sessions').add({'site_id': 's1'});
      await db.collection('scan_sessions').add({'site_id': 's1'});
      await db.collection('pipe_segments').add({'verification_status': 'suspected'});
      await db.collection('pipe_segments').add({'verification_status': 'documented'});
      await db.collection('pipe_networks').add({'verification_status': 'physically_verified'});
      await db.collection('risk_zones').add({'status': 'open'});
      await db.collection('risk_zones').add({'status': 'closed'});
      await db.collection('audit_logs').add({
        'action': 'create', 'collection': 'scan_sessions', 'document_id': 'x',
        'site_id': 's1', 'actor_id': 'u', 'actor_role': 'inspector', 'label': 'SCAN-001',
        'at': Timestamp.fromDate(DateTime(2026, 11, 28)),
      });
      await db.collection('audit_logs').add({
        'action': 'role_change', 'collection': 'users', 'document_id': 'u',
        'site_id': '', 'actor_id': 'a', 'actor_role': 'administrator', 'label': 'x',
        'at': Timestamp.fromDate(DateTime(2026, 11, 29)),
      });

      final snap = await FirestoreDashboardRepository(db).loadSnapshot(includeDemoData: true);
      expect(snap.containsDemoData, isFalse, reason: 'demo data is never mixed with real data');
      expect(snap.stats.totalInspections, 1);
      expect(snap.stats.totalScanSessions, 2);
      expect(snap.stats.suspectedLocations, 1, reason: 'one suspected segment, no suspected network');
      expect(snap.stats.verifiedNetworks, 1);
      expect(snap.stats.openRiskZones, 1);
      expect(snap.recentActivities, hasLength(1), reason: 'user-admin entries are not site activity');
      expect(snap.recentActivities.single.reference, 'SCAN-001');
      expect(snap.recentActivities.single.siteName, 'Usine Nord');
    });
  });

  group('Media storage', () {
    const actor = AuditActor(uid: 'u-1', role: 'inspector');
    final jpeg = Uint8List.fromList(List.generate(1024, (i) => i % 256));

    test('rejects unsupported types, empty and oversized files', () {
      expect(MediaPolicy.rejectReason('application/x-msdownload', 10), 'unsupported_content_type');
      expect(MediaPolicy.rejectReason('image/jpeg', 0), 'empty_file');
      expect(MediaPolicy.rejectReason('image/jpeg', MediaPolicy.maxImageBytes + 1), 'file_too_large');
      expect(MediaPolicy.rejectReason('video/mp4', 50 * 1024 * 1024), isNull);
    });

    test('uploads to Storage with attribution + hash, then records it', () async {
      final storage = MockFirebaseStorage();
      final db = FakeFirebaseFirestore();
      final service = MediaService(
        FirebaseMediaStorageRepository(storage),
        FirestoreRecordRepository<ScanImage>(db, Codecs.scanImages, () => actor),
        () => actor,
      );
      final img = await service.addToSession(
        siteId: 'site-1', sessionId: 'sess-1', bytes: jpeg,
        contentType: 'image/jpeg', capturedAt: DateTime(2026, 11, 28),
      );
      expect(img.storagePath, startsWith('sites/site-1/scan_sessions/sess-1/'));
      expect(img.storagePath, endsWith('.jpg'));
      expect(img.sha256, sha256Hex(jpeg));
      expect(img.sizeBytes, 1024);
      expect(img.meta.createdBy, 'u-1');

      final meta = await storage.ref(img.storagePath).getMetadata();
      expect(meta.contentType, 'image/jpeg');
      expect(meta.customMetadata?['uploaded_by'], 'u-1');
      expect(meta.customMetadata?['sha256'], img.sha256);
      expect(await FirebaseMediaStorageRepository(storage).download(img.storagePath), jpeg);
    });

    test('removes the uploaded file when the record cannot be written', () async {
      final storage = InMemoryMediaStorageRepository();
      final failingImages = _FailingRepository();
      final service = MediaService(storage, failingImages, () => actor);
      await expectLater(
        service.addToSession(siteId: 'site-1', sessionId: 's', bytes: jpeg,
            contentType: 'image/jpeg', capturedAt: DateTime(2026)),
        throwsA(isA<StateError>()),
      );
      expect(storage.objects, isEmpty);
    });

    test('rejected media are never uploaded nor recorded', () async {
      final storage = InMemoryMediaStorageRepository();
      final images = InMemoryRecordRepository<ScanImage>(Codecs.scanImages, () => actor, InMemoryAuditStore());
      final service = MediaService(storage, images, () => actor);
      await expectLater(
        service.addToSession(siteId: 'site-1', sessionId: 's', bytes: jpeg,
            contentType: 'application/pdf', capturedAt: DateTime(2026)),
        throwsA(isA<MediaRejectedException>()),
      );
      expect(storage.objects, isEmpty);
      expect(await images.watchBySite('site-1').first, isEmpty);
    });
  });
}

class _FailingRepository extends InMemoryRecordRepository<ScanImage> {
  _FailingRepository()
      : super(Codecs.scanImages, () => const AuditActor(uid: 'u', role: 'inspector'), InMemoryAuditStore());

  @override
  Future<ScanImage> create(ScanImage draft) async => throw StateError('network down');
}

