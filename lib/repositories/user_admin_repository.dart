import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';

import '../models/app_user.dart';
import '../models/firestore_fields.dart';
import '../models/user_profile.dart';
import 'local_demo_auth_repository.dart';

enum UserAdminErrorCode { unavailableInDemoMode, permissionDenied, invalidArgument, selfLockout, unknown }

class UserAdminException implements Exception {
  const UserAdminException(this.code);
  final UserAdminErrorCode code;
  @override
  String toString() => 'UserAdminException(${code.name})';
}

/// User access management (administrators only).
abstract class UserAdminRepository {
  /// False when role changes cannot be performed (demo mode).
  bool get canManage;

  Stream<List<UserProfile>> watchUsers();

  /// [role] null = revoke access (account becomes pending).
  Future<void> setRole(String uid, UserRole? role);

  Future<void> setActive(String uid, bool active);
}

/// Users listed from Firestore; changes go through callable Cloud Functions,
/// which verify the caller is an administrator, update the custom claim
/// and write the audit trail.
class FirebaseUserAdminRepository implements UserAdminRepository {
  FirebaseUserAdminRepository(this._db, this._functions);

  final FirebaseFirestore _db;

  /// Resolved lazily: listing users does not need Cloud Functions.
  final FirebaseFunctions Function() _functions;

  @override
  bool get canManage => true;

  @override
  Stream<List<UserProfile>> watchUsers() => _db
      .collection('users')
      .orderBy('email')
      .snapshots()
      .map((q) => q.docs.map((d) => UserProfile.fromMap(d.id, d.data())).toList());

  Future<void> _call(String name, Map<String, Object?> data) async {
    try {
      await _functions().httpsCallable(name).call<Object?>(data);
    } on FirebaseFunctionsException catch (e) {
      throw UserAdminException(switch (e.code) {
        'permission-denied' || 'unauthenticated' => UserAdminErrorCode.permissionDenied,
        'invalid-argument' => UserAdminErrorCode.invalidArgument,
        'failed-precondition' => UserAdminErrorCode.selfLockout,
        _ => UserAdminErrorCode.unknown,
      });
    }
  }

  @override
  Future<void> setRole(String uid, UserRole? role) => _call('setUserRole', {
        'uid': uid,
        'role': role == null ? null : Fields.enumWire(role),
      });

  @override
  Future<void> setActive(String uid, bool active) =>
      _call('setUserActive', {'uid': uid, 'active': active});
}

/// Demo mode: lists the demo accounts read-only.
class DemoUserAdminRepository implements UserAdminRepository {
  const DemoUserAdminRepository();

  @override
  bool get canManage => false;

  @override
  Stream<List<UserProfile>> watchUsers() => Stream.value([
        for (final a in LocalDemoAuthRepository.accounts)
          UserProfile(
            uid: a.user.id,
            email: a.user.email,
            displayName: a.user.displayName,
            role: a.user.role,
          ),
      ]);

  @override
  Future<void> setRole(String uid, UserRole? role) async =>
      throw const UserAdminException(UserAdminErrorCode.unavailableInDemoMode);

  @override
  Future<void> setActive(String uid, bool active) async =>
      throw const UserAdminException(UserAdminErrorCode.unavailableInDemoMode);
}
