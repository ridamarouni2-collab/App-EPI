import 'package:cloud_firestore/cloud_firestore.dart' show FirebaseException;
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../models/app_user.dart';
import '../../models/verification_status.dart';
import '../../repositories/auth_repository.dart';
import '../../repositories/media_storage_repository.dart';
import '../../repositories/record_repository.dart';
import '../services/location_service.dart';
import '../../repositories/user_admin_repository.dart';

extension L10nContext on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);
}

extension UserRoleL10n on UserRole {
  String label(AppLocalizations l10n) => switch (this) {
        UserRole.administrator => l10n.roleAdministrator,
        UserRole.maintenance => l10n.roleMaintenance,
        UserRole.hse => l10n.roleHse,
        UserRole.inspector => l10n.roleInspector,
      };
}

extension VerificationStatusL10n on VerificationStatus {
  String label(AppLocalizations l10n) => switch (this) {
        VerificationStatus.suspected => l10n.statusSuspected,
        VerificationStatus.documented => l10n.statusDocumented,
        VerificationStatus.physicallyVerified => l10n.statusPhysicallyVerified,
        VerificationStatus.rejected => l10n.statusRejected,
      };
}

extension AuthErrorL10n on AuthErrorCode {
  String message(AppLocalizations l10n) => switch (this) {
        AuthErrorCode.invalidCredentials => l10n.errorInvalidCredentials,
        AuthErrorCode.unavailableInDemoMode => l10n.errorUnavailableInDemo,
        AuthErrorCode.network => l10n.errorNetwork,
        AuthErrorCode.unknown => l10n.errorUnknown,
        AuthErrorCode.accountNotActivated => l10n.errorAccountNotActivated,
        AuthErrorCode.accountDisabled => l10n.errorAccountDisabled,
        AuthErrorCode.tooManyRequests => l10n.errorTooManyRequests,
      };
}

extension UserAdminErrorL10n on UserAdminErrorCode {
  String message(AppLocalizations l10n) => switch (this) {
        UserAdminErrorCode.unavailableInDemoMode => l10n.errorUnavailableInDemo,
        UserAdminErrorCode.permissionDenied => l10n.userAdminPermissionDenied,
        UserAdminErrorCode.invalidArgument => l10n.userAdminInvalid,
        UserAdminErrorCode.selfLockout => l10n.userAdminSelfLockout,
        UserAdminErrorCode.unknown => l10n.errorUnknown,
      };
}

extension LocationFailureL10n on LocationFailure {
  String message(AppLocalizations l10n) => switch (this) {
        LocationFailure.serviceDisabled => l10n.gpsServiceDisabled,
        LocationFailure.permissionDenied => l10n.gpsPermissionDenied,
        LocationFailure.permissionDeniedForever => l10n.gpsPermissionDeniedForever,
        LocationFailure.timeout => l10n.gpsTimeout,
        LocationFailure.unavailable => l10n.gpsUnavailable,
      };
}

String mediaErrorMessage(AppLocalizations l10n, String code) => switch (code) {
      'file_too_large' => l10n.errorFileTooLarge,
      'unsupported_content_type' => l10n.errorUnsupportedType,
      'empty_file' => l10n.errorEmptyFile,
      _ => l10n.uploadFailed,
    };

/// User-facing message for errors raised by repositories / services.
String errorMessage(AppLocalizations l10n, Object error) => switch (error) {
      RecordValidationException(:final errors) => l10n.errorValidation(errors.join(', ')),
      ConcurrentModificationException() => l10n.errorConcurrent,
      MediaRejectedException(:final reason) => mediaErrorMessage(l10n, reason),
      FirebaseException(code: 'permission-denied') => l10n.errorPermission,
      FirebaseException(code: 'unavailable') => l10n.errorNetwork,
      _ => l10n.errorUnknown,
    };
