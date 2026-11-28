import '../../models/app_user.dart';
import '../../models/record_meta.dart';

/// Client-side mirror of the Firestore rules, used only to hide actions the
/// server would refuse. The rules remain the authority.
abstract final class Permissions {
  static bool isHseOrAdmin(AppUser? u) =>
      u != null && (u.role == UserRole.hse || u.role == UserRole.administrator);

  static bool canCreateSite(AppUser? u) => u?.role == UserRole.administrator;

  /// scan_sessions / scan_images updates: creator, HSE or administrator.
  static bool canEditRecord(AppUser? u, SiteRecord r) =>
      u != null && (r.meta.createdBy == u.id || isHseOrAdmin(u));
}
