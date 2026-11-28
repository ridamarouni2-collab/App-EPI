import '../../models/app_user.dart';
import '../../models/record_meta.dart';
import '../../models/verification_status.dart';

/// Client-side mirror of the Firestore rules, used only to hide actions the
/// server would refuse. The rules remain the authority.
abstract final class Permissions {
  static bool isHseOrAdmin(AppUser? u) =>
      u != null && (u.role == UserRole.hse || u.role == UserRole.administrator);

  static bool canCreateSite(AppUser? u) => u?.role == UserRole.administrator;

  /// Maintenance / HSE / administrator: may confirm networks and manage
  /// mapping documentation (reference points, drawings).
  static bool canConfirmNetworks(AppUser? u) =>
      u != null && (u.role == UserRole.maintenance || u.role == UserRole.hse || u.role == UserRole.administrator);

  /// pipe_networks / pipe_segments updates (see firestore.rules).
  static bool canEditNetwork(AppUser? u, SiteRecord n) =>
      u != null && (canConfirmNetworks(u) || n.meta.createdBy == u.id);

  /// Inspectors may only record hypotheses.
  static List<VerificationStatus> statusChoices(AppUser? u) => canConfirmNetworks(u)
      ? VerificationStatus.values
      : const [VerificationStatus.suspected, VerificationStatus.rejected];

  /// scan_sessions / scan_images updates: creator, HSE or administrator.
  static bool canEditRecord(AppUser? u, SiteRecord r) =>
      u != null && (r.meta.createdBy == u.id || isHseOrAdmin(u));
}
