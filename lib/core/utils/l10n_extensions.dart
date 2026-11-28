import 'package:cloud_firestore/cloud_firestore.dart' show FirebaseException;
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../models/ai_observation.dart';
import '../../models/app_user.dart';
import '../../models/corrective_action.dart';
import '../../models/risk_zone.dart';
import '../../models/pipe_enums.dart';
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
      RecordValidationException(:final errors) =>
        l10n.errorValidation(errors.map((c) => validationMessage(l10n, c)).join(' · ')),
      ConcurrentModificationException() => l10n.errorConcurrent,
      MediaRejectedException(:final reason) => mediaErrorMessage(l10n, reason),
      FirebaseException(code: 'permission-denied') => l10n.errorPermission,
      FirebaseException(code: 'unavailable') => l10n.errorNetwork,
      _ => l10n.errorUnknown,
    };

extension VisualIndicatorL10n on VisualIndicator {
  String label(AppLocalizations l10n) => switch (this) {
        VisualIndicator.inspectionCover => l10n.indicatorInspectionCover,
        VisualIndicator.manhole => l10n.indicatorManhole,
        VisualIndicator.concreteRepair => l10n.indicatorConcreteRepair,
        VisualIndicator.surfaceCrack => l10n.indicatorSurfaceCrack,
        VisualIndicator.waterStain => l10n.indicatorWaterStain,
        VisualIndicator.pipeAccessPoint => l10n.indicatorPipeAccessPoint,
        VisualIndicator.surfaceMarking => l10n.indicatorSurfaceMarking,
      };

  String description(AppLocalizations l10n, Map<String, Object?> details) => switch (this) {
        VisualIndicator.inspectionCover => l10n.descInspectionCover,
        VisualIndicator.manhole => l10n.descManhole,
        VisualIndicator.concreteRepair => l10n.descConcreteRepair,
        VisualIndicator.surfaceCrack => l10n.descSurfaceCrack,
        VisualIndicator.waterStain => l10n.descWaterStain,
        VisualIndicator.pipeAccessPoint => l10n.descPipeAccessPoint,
        VisualIndicator.surfaceMarking =>
          l10n.descSurfaceMarking(colourLabel(l10n, details['colour'] as String?)),
      };

  String recommendedAction(AppLocalizations l10n) => switch (this) {
        VisualIndicator.inspectionCover || VisualIndicator.manhole => l10n.actionCover,
        VisualIndicator.concreteRepair => l10n.actionConcreteRepair,
        VisualIndicator.surfaceCrack => l10n.actionCrack,
        VisualIndicator.waterStain => l10n.actionWaterStain,
        VisualIndicator.pipeAccessPoint => l10n.actionAccessPoint,
        VisualIndicator.surfaceMarking => l10n.actionMarking,
      };
}

String colourLabel(AppLocalizations l10n, String? colour) => switch (colour) {
      'red' => l10n.colourRed,
      'orange' => l10n.colourOrange,
      'yellow' => l10n.colourYellow,
      'green' => l10n.colourGreen,
      'blue' => l10n.colourBlue,
      'purple' => l10n.colourPurple,
      _ => '—',
    };

extension ReviewStatusL10n on ReviewStatus {
  String label(AppLocalizations l10n) => switch (this) {
        ReviewStatus.pending => l10n.reviewPending,
        ReviewStatus.confirmedVisual => l10n.reviewConfirmed,
        ReviewStatus.dismissed => l10n.reviewDismissed,
      };
}

extension PipeMaterialL10n on PipeMaterial {
  String label(AppLocalizations l10n) => switch (this) {
        PipeMaterial.pvc => 'PVC',
        PipeMaterial.pehd => 'PEHD',
        PipeMaterial.ppr => 'PPR',
        PipeMaterial.other => l10n.materialOther,
        PipeMaterial.unknown => l10n.materialUnknown,
      };
}

extension SourceTypeL10n on SourceType {
  String label(AppLocalizations l10n) => switch (this) {
        SourceType.aiHypothesis => l10n.sourceAiHypothesis,
        SourceType.visualObservation => l10n.sourceVisualObservation,
        SourceType.engineeringDrawing => l10n.sourceEngineeringDrawing,
        SourceType.fieldVerification => l10n.sourceFieldVerification,
        SourceType.gprSurvey => l10n.sourceGprSurvey,
      };
}

/// Human-readable text for validation codes raised by the models.
String validationMessage(AppLocalizations l10n, String code) => switch (code) {
      'depth_requires_validated_source' => l10n.valDepthRequiresSource,
      'depth_reference_required' => l10n.valDepthReferenceRequired,
      'depth_out_of_range' => l10n.valDepthOutOfRange,
      'ai_hypothesis_cannot_be_confirmed' => l10n.valAiCannotBeConfirmed,
      'diameter_out_of_range' => l10n.valDiameterOutOfRange,
      'pipe_id_required' || 'name_required' || 'reference_required' || 'title_required' || 'code_required' =>
        l10n.fieldRequired,
      'route_needs_2_points' => l10n.valRouteNeeds2Points,
      'polygon_needs_3_points' => l10n.valPolygonNeeds3Points,
      'buffer_out_of_range' => l10n.valBufferOutOfRange,
      'calibration_points_identical' => l10n.valCalibrationIdentical,
      _ => code,
    };

extension RiskLevelL10n on RiskLevel {
  String label(AppLocalizations l10n) => switch (this) {
        RiskLevel.low => l10n.riskLow,
        RiskLevel.medium => l10n.riskMedium,
        RiskLevel.high => l10n.riskHigh,
        RiskLevel.critical => l10n.riskCritical,
      };
}

extension RiskZoneTypeL10n on RiskZoneType {
  String label(AppLocalizations l10n) => switch (this) {
        RiskZoneType.drillingProhibited => l10n.zoneDrillingProhibited,
        RiskZoneType.undergroundUtility => l10n.zoneUndergroundUtility,
      };
}

extension ActionStatusL10n on ActionStatus {
  String label(AppLocalizations l10n) => switch (this) {
        ActionStatus.open => l10n.actionOpen,
        ActionStatus.inProgress => l10n.actionInProgress,
        ActionStatus.done => l10n.actionDone,
        ActionStatus.validated => l10n.actionValidated,
        ActionStatus.cancelled => l10n.actionCancelled,
      };
}
