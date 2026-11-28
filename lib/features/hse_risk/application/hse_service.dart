import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/backend/repository_providers.dart';
import '../../../core/utils/geometry.dart';
import '../../../models/app_user.dart';
import '../../../models/corrective_action.dart';
import '../../../models/geo.dart';
import '../../../models/pipe_network.dart';
import '../../../models/record_meta.dart';
import '../../../models/risk_zone.dart';
import '../../../models/verification_status.dart';
import '../../../repositories/record_repository.dart';
import '../../authentication/application/auth_providers.dart';

final siteZonesProvider = StreamProvider.family<List<RiskZone>, String>(
  (ref, siteId) => ref.watch(riskZonesRepositoryProvider).watchBySite(siteId),
);
final siteActionsProvider = StreamProvider.family<List<CorrectiveAction>, String>(
  (ref, siteId) => ref.watch(correctiveActionsRepositoryProvider).watchBySite(siteId),
);

final hseServiceProvider = Provider<HseService>((ref) => HseService(
      ref.watch(riskZonesRepositoryProvider),
      ref.watch(correctiveActionsRepositoryProvider),
      () => ref.read(currentUserProvider),
    ));

/// Outcome of checking a planned drilling point.
class DrillCheckResult {
  const DrillCheckResult({required this.zones, required this.nearbyNetworks});

  /// Open zones that contain the point.
  final List<RiskZone> zones;

  /// Recorded routes (any status but rejected) closer than the threshold.
  final List<(PipeNetwork, double)> nearbyNetworks;

  bool get prohibited => zones.any((z) => z.drillingProhibited);
  bool get hasWarning => zones.isNotEmpty || nearbyNetworks.isNotEmpty;
}

class HseService {
  HseService(this._zones, this._actions, this._user, {DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  final RecordRepository<RiskZone> _zones;
  final RecordRepository<CorrectiveAction> _actions;
  final AppUser? Function() _user;
  final DateTime Function() _clock;

  /// Distance under which a recorded route triggers a warning.
  static const nearNetworkMeters = 2.0;

  static bool canManage(AppUser? u) => u != null && (u.role == UserRole.hse || u.role == UserRole.administrator);

  static bool canProgress(AppUser? u, CorrectiveAction a) =>
      canManage(u) || (u != null && a.responsibleUid == u.id);

  static bool isOverdue(CorrectiveAction a, DateTime now) =>
      (a.status == ActionStatus.open || a.status == ActionStatus.inProgress) &&
      a.deadline.isBefore(DateTime(now.year, now.month, now.day));

  AppUser _me() => _user() ?? (throw const NotSignedInException());

  static bool contains(RiskZone z, RoutePoint p) => switch (z.geometry) {
        ZoneGeometry.polygon => pointInPolygon(p, z.polygon),
        ZoneGeometry.corridor => distanceToPolyline(p, z.corridorRoute) <= (z.bufferMeters ?? 0),
      };

  /// Local-frame drilling check. A clear result only means nothing is
  /// *recorded* here; the UI never presents it as "safe".
  static DrillCheckResult check(RoutePoint p, List<RiskZone> zones, List<PipeNetwork> networks) {
    bool local(RiskZone z) => z.coordinateSystem == CoordinateSystem.localSite;
    final inside = zones.where((z) => z.isOpen && local(z) && contains(z, p)).toList()
      ..sort((a, b) => b.riskLevel.index.compareTo(a.riskLevel.index));
    final near = <(PipeNetwork, double)>[
      for (final n in networks)
        if (n.coordinateSystem == CoordinateSystem.localSite &&
            n.verificationStatus != VerificationStatus.rejected &&
            n.routeCoordinates.length >= 2)
          (n, distanceToPolyline(p, n.routeCoordinates)),
    ].where((e) => e.$2 <= nearNetworkMeters).toList()
      ..sort((a, b) => a.$2.compareTo(b.$2));
    return DrillCheckResult(zones: inside, nearbyNetworks: near);
  }

  Future<RiskZone> createPolygonZone({
    required String siteId,
    required String code,
    required String name,
    required RiskZoneType type,
    required RiskLevel level,
    required List<RoutePoint> polygon,
    String? comments,
  }) =>
      _zones.create(RiskZone(
        meta: RecordMeta.draft(siteId),
        code: code.trim(),
        name: name.trim(),
        zoneType: type,
        riskLevel: level,
        geometry: ZoneGeometry.polygon,
        polygon: polygon,
        drillingProhibited: true,
        comments: _opt(comments),
      ));

  /// No-drill corridor of ±[bufferMeters] around a network's current route.
  Future<RiskZone> createCorridorZone({
    required PipeNetwork network,
    required String code,
    required String name,
    required RiskLevel level,
    required double bufferMeters,
    String? comments,
  }) =>
      _zones.create(RiskZone(
        meta: RecordMeta.draft(network.meta.siteId),
        code: code.trim(),
        name: name.trim(),
        zoneType: RiskZoneType.drillingProhibited,
        riskLevel: level,
        coordinateSystem: network.coordinateSystem,
        geometry: ZoneGeometry.corridor,
        corridorRoute: network.routeCoordinates,
        bufferMeters: bufferMeters,
        drillingProhibited: true,
        relatedNetworkIds: [network.meta.id],
        comments: _opt(comments),
      ));

  Future<RiskZone> setZoneStatus(RiskZone z, RiskZoneStatus status) => _zones.update(z.copyWith(status: status));

  Future<RiskZone> addComment(RiskZone z, String text) {
    final me = _me();
    return _zones.update(z.copyWith(journal: [
      ...z.journal,
      ZoneComment(by: me.id, byName: me.displayName, at: _clock(), text: text.trim()),
    ]));
  }

  Future<CorrectiveAction> createAction({
    required String siteId,
    required String title,
    required String responsibleName,
    required DateTime deadline,
    String? description,
    String? responsibleUid,
    String? riskZoneId,
  }) =>
      _actions.create(CorrectiveAction(
        meta: RecordMeta.draft(siteId),
        title: title.trim(),
        description: _opt(description),
        responsibleName: responsibleName.trim(),
        responsibleUid: responsibleUid,
        deadline: deadline,
        riskZoneId: riskZoneId,
      ));

  /// Moves an action through its workflow. Validation is signed by the
  /// current HSE / administrator user.
  Future<CorrectiveAction> setActionStatus(CorrectiveAction a, ActionStatus status, {String? comment}) {
    final me = _me();
    return _actions.update(CorrectiveAction(
      meta: a.meta,
      title: a.title,
      description: a.description,
      responsibleName: a.responsibleName,
      responsibleUid: a.responsibleUid,
      deadline: a.deadline,
      status: status,
      riskZoneId: a.riskZoneId,
      inspectionId: a.inspectionId,
      validationComment: status == ActionStatus.validated ? _opt(comment) : a.validationComment,
      validatedBy: status == ActionStatus.validated ? me.id : a.validatedBy,
    ));
  }

  static String? _opt(String? v) => (v == null || v.trim().isEmpty) ? null : v.trim();
}
