import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb;

import '../models/app_user.dart';
import '../models/firestore_fields.dart';
import 'auth_repository.dart';

/// Firebase Authentication backend.
///
/// The role is read from the `role` custom claim, set only by the
/// `setUserRole` Cloud Function (Admin SDK). Accounts without a role are
/// "pending activation" and cannot enter the app.
class FirebaseAuthRepository extends AuthRepository {
  FirebaseAuthRepository(this._auth, this._db) {
    _sub = _auth.idTokenChanges().listen(_onTokenChanged);
  }

  final fb.FirebaseAuth _auth;
  final FirebaseFirestore _db;
  late final StreamSubscription<fb.User?> _sub;
  final _firstEvent = Completer<void>();

  AppUser? _currentUser;

  @override
  AppUser? get currentUser => _currentUser;

  @override
  bool get isDemo => false;

  static UserRole? roleFromClaims(Map<String, dynamic>? claims) =>
      Fields.enumOrNull(UserRole.values, claims?['role']);

  Future<AppUser?> _resolve(fb.User user, {bool forceRefresh = false}) async {
    final token = await user.getIdTokenResult(forceRefresh);
    final role = roleFromClaims(token.claims);
    if (role == null) return null;
    String? profileName;
    try {
      final profile = await _db.collection('users').doc(user.uid).get();
      profileName = Fields.stringOrNull(profile.data()?['display_name']);
    } on FirebaseException {
      // Profile is optional for display purposes; the claim is authoritative.
    }
    return AppUser(
      id: user.uid,
      email: user.email ?? '',
      displayName: profileName ?? user.displayName ?? (user.email ?? '').split('@').first,
      role: role,
    );
  }

  Future<void> _onTokenChanged(fb.User? user) async {
    AppUser? next;
    if (user != null) {
      try {
        next = await _resolve(user);
      } catch (_) {
        next = null;
      }
    }
    final changed = next?.id != _currentUser?.id || next?.role != _currentUser?.role;
    _currentUser = next;
    if (!_firstEvent.isCompleted) _firstEvent.complete();
    if (changed) notifyListeners();
  }

  bool _restored = false;

  @override
  bool get isRestored => _restored;

  @override
  Future<void> restoreSession() async {
    await _firstEvent.future.timeout(const Duration(seconds: 10), onTimeout: () {});
    _restored = true;
  }

  static AuthErrorCode mapError(fb.FirebaseAuthException e) => switch (e.code) {
        'invalid-credential' ||
        'wrong-password' ||
        'user-not-found' ||
        'invalid-email' ||
        'INVALID_LOGIN_CREDENTIALS' =>
          AuthErrorCode.invalidCredentials,
        'user-disabled' => AuthErrorCode.accountDisabled,
        'too-many-requests' => AuthErrorCode.tooManyRequests,
        'network-request-failed' => AuthErrorCode.network,
        _ => AuthErrorCode.unknown,
      };

  @override
  Future<AppUser> signInWithEmail({required String email, required String password}) async {
    try {
      final cred = await _auth.signInWithEmailAndPassword(email: email.trim(), password: password);
      final user = await _resolve(cred.user!, forceRefresh: true);
      if (user == null) {
        await _auth.signOut();
        throw const AuthException(AuthErrorCode.accountNotActivated);
      }
      _currentUser = user;
      notifyListeners();
      return user;
    } on fb.FirebaseAuthException catch (e) {
      throw AuthException(mapError(e));
    }
  }

  @override
  Future<void> sendPasswordResetEmail(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on fb.FirebaseAuthException catch (e) {
      // Do not reveal whether an account exists (account enumeration).
      if (e.code == 'user-not-found') return;
      throw AuthException(mapError(e));
    }
  }

  @override
  Future<void> signOut() async {
    await _auth.signOut();
    _currentUser = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }
}
