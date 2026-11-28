import 'firestore_fields.dart';
import 'geo.dart';
import 'record_meta.dart';

enum RiskLevel { low, medium, high, critical }

enum RiskZoneType { drillingProhibited, undergroundUtility }

enum RiskZoneStatus { open, closed }

class RiskZone implements SiteRecord {
  const RiskZone({
    required this.meta,
    required this.code,
    required this.name,
    required this.zoneType,
    required this.riskLevel,
    this.status = RiskZoneStatus.open,
    this.coordinateSystem = CoordinateSystem.localSite,
    this.polygon = const [],
    this.drillingProhibited = true,
    this.relatedNetworkIds = const [],
    this.comments,
  });

  @override
  final RecordMeta meta;
  final String code;
  final String name;
  final RiskZoneType zoneType;
  final RiskLevel riskLevel;
  final RiskZoneStatus status;
  final CoordinateSystem coordinateSystem;
  final List<RoutePoint> polygon;
  final bool drillingProhibited;
  final List<String> relatedNetworkIds;
  final String? comments;

  @override
  String get auditLabel => code;

  @override
  List<String> validate() => [
        if (code.trim().isEmpty) 'code_required',
        if (name.trim().isEmpty) 'name_required',
        if (polygon.isNotEmpty && polygon.length < 3) 'polygon_needs_3_points',
        if (zoneType == RiskZoneType.drillingProhibited && !drillingProhibited)
          'drilling_zone_must_prohibit_drilling',
      ];

  @override
  Map<String, Object?> toFields() => {
        'code': code,
        'name': name,
        'zone_type': Fields.enumWire(zoneType),
        'risk_level': Fields.enumWire(riskLevel),
        'status': Fields.enumWire(status),
        'coordinate_system': Fields.enumWire(coordinateSystem),
        'polygon': [for (final p in polygon) p.toMap()],
        'drilling_prohibited': drillingProhibited,
        'related_network_ids': relatedNetworkIds,
        'comments': comments,
      };

  factory RiskZone.fromMap(String id, Map<String, Object?> m) => RiskZone(
        meta: RecordMeta.fromMap(id, m),
        code: Fields.string(m['code']),
        name: Fields.string(m['name']),
        zoneType: Fields.enumFrom(
            RiskZoneType.values, m['zone_type'], RiskZoneType.undergroundUtility),
        riskLevel: Fields.enumFrom(RiskLevel.values, m['risk_level'], RiskLevel.high),
        status: Fields.enumFrom(RiskZoneStatus.values, m['status'], RiskZoneStatus.open),
        coordinateSystem: Fields.enumFrom(
            CoordinateSystem.values, m['coordinate_system'], CoordinateSystem.localSite),
        polygon: RoutePoint.listFrom(m['polygon']),
        drillingProhibited: Fields.boolean(m['drilling_prohibited'], true),
        relatedNetworkIds: Fields.strings(m['related_network_ids']),
        comments: Fields.stringOrNull(m['comments']),
      );

  RiskZone copyWith({RecordMeta? meta, RiskZoneStatus? status, RiskLevel? riskLevel, String? comments}) =>
      RiskZone(
        meta: meta ?? this.meta,
        code: code,
        name: name,
        zoneType: zoneType,
        riskLevel: riskLevel ?? this.riskLevel,
        status: status ?? this.status,
        coordinateSystem: coordinateSystem,
        polygon: polygon,
        drillingProhibited: drillingProhibited,
        relatedNetworkIds: relatedNetworkIds,
        comments: comments ?? this.comments,
      );
}
