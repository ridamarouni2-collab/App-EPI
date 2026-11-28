import 'app_user.dart';
import 'firestore_fields.dart';

/// Document of the `users` collection. Role and activation are written only
/// by Cloud Functions (Admin SDK); the authoritative role is the custom claim.
class UserProfile {
  const UserProfile({
    required this.uid,
    required this.email,
    required this.displayName,
    this.role,
    this.active = true,
    this.siteIds = const [],
    this.createdAt,
    this.updatedAt,
  });

  final String uid;
  final String email;
  final String displayName;

  /// Null until an administrator assigns a role.
  final UserRole? role;
  final bool active;
  final List<String> siteIds;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory UserProfile.fromMap(String uid, Map<String, Object?> m) => UserProfile(
        uid: uid,
        email: Fields.string(m['email']),
        displayName: Fields.string(m['display_name']),
        role: Fields.enumOrNull(UserRole.values, m['role']),
        active: Fields.boolean(m['active'], true),
        siteIds: Fields.strings(m['site_ids']),
        createdAt: Fields.date(m['created_at']),
        updatedAt: Fields.date(m['updated_at']),
      );
}
