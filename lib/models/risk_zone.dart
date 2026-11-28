import 'firestore_fields.dart';
import 'geo.dart';
import 'record_meta.dart';

enum RiskLevel { low, medium, high, critical }

enum RiskZoneType { drillingProhibited, undergroundUtility }

enum RiskZoneStatus { open, closed }

/// Polygon drawn on the map, or corridor of ±[RiskZone.bufferMeters]
/// around a pipe route (typical no-drill buffer).
enum ZoneGeometry { polygon, corridor }

/// Entry of the zone's inspection log (append-only in practice).
class ZoneComment {
  const ZoneComment({required this.by, required this.byName, required this.at, required this.text});
  final String by;
  final String byName;
  final DateTime at;
  final String text;

  Map<String, Object?> toMap() => {'by': by, 'by_name': byName, 'at': Fields.timestamp(at), 'text': text};

  static ZoneComment? fromMap(Map<String, Object?> m) {
    final at = Fields.date(m['at']);
    final text = Fields.stringOrNull(m['text']);
    if (at == null || text == null) return null;
    return ZoneComment(by: Fields.string(m['by']), byName: Fields.string(m['by_name']), at: at, text: text);
  }
}

class RiskZone implements SiteRecord {
  const RiskZone({
    required this.meta,
    required this.code,
    required this.name,
    required this.zoneType,
    required this.riskLevel,
    this.status = RiskZoneStatus.open,
    this.coordinateSystem = CoordinateSystem.localSite,
    this.geometry = ZoneGeometry.polygon,
    this.polygon = const [],
    this.corridorRoute = const [],
    this.bufferMeters,
    this.drillingProhibited = true,
    this.relatedNetworkIds = const [],
    this.comments,
    this.journal = const [],
  });

  static const maxBufferMeters = 20.0;

  @override
  final RecordMeta meta;
  final String code;
  final String name;
  final RiskZoneType zoneType;
  final RiskLevel riskLevel;
  final RiskZoneStatus status;
  final CoordinateSystem coordinateSystem;
  final ZoneGeometry geometry;
  final List<RoutePoint> polygon;

  /// Snapshot of the route the corridor was generated from.
  final List<RoutePoint> corridorRoute;
  final double? bufferMeters;
  final bool drillingProhibited;
  final List<String> relatedNetworkIds;
  final String? comments;
  final List<ZoneComment> journal;

  bool get isOpen => status == RiskZoneStatus.open;

  @override
  String get auditLabel => code;

  @override
  List<String> validate() => [
        if (code.trim().isEmpty) 'code_required',
        if (name.trim().isEmpty) 'name_required',
        if (geometry == ZoneGeometry.polygon && polygon.length < 3) 'polygon_needs_3_points',
        if (geometry == ZoneGeometry.corridor && corridorRoute.length < 2) 'route_needs_2_points',
        if (geometry == ZoneGeometry.corridor &&
            (bufferMeters == null || bufferMeters! <= 0 || bufferMeters! > maxBufferMeters))
          'buffer_out_of_range',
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
        'geometry': Fields.enumWire(geometry),
        'polygon': [for (final p in polygon) p.toMap()],
        'corridor_route': [for (final p in corridorRoute) p.toMap()],
        'buffer_m': bufferMeters,
        'drilling_prohibited': drillingProhibited,
        'related_network_ids': relatedNetworkIds,
        'comments': comments,
        'journal': [for (final c in journal) c.toMap()],
      };

  factory RiskZone.fromMap(String id, Map<String, Object?> m) => RiskZone(
        meta: RecordMeta.fromMap(id, m),
        code: Fields.string(m['code']),
        name: Fields.string(m['name']),
        zoneType: Fields.enumFrom(RiskZoneType.values, m['zone_type'], RiskZoneType.undergroundUtility),
        riskLevel: Fields.enumFrom(RiskLevel.values, m['risk_level'], RiskLevel.high),
        status: Fields.enumFrom(RiskZoneStatus.values, m['status'], RiskZoneStatus.open),
        coordinateSystem:
            Fields.enumFrom(CoordinateSystem.values, m['coordinate_system'], CoordinateSystem.localSite),
        geometry: Fields.enumFrom(ZoneGeometry.values, m['geometry'], ZoneGeometry.polygon),
        polygon: RoutePoint.listFrom(m['polygon']),
        corridorRoute: RoutePoint.listFrom(m['corridor_route']),
        bufferMeters: Fields.doubleOrNull(m['buffer_m']),
        drillingProhibited: Fields.boolean(m['drilling_prohibited'], true),
        relatedNetworkIds: Fields.strings(m['related_network_ids']),
        comments: Fields.stringOrNull(m['comments']),
        journal: Fields.maps(m['journal']).map(ZoneComment.fromMap).whereType<ZoneComment>().toList(),
      );

  RiskZone copyWith({
    RecordMeta? meta,
    RiskZoneStatus? status,
    RiskLevel? riskLevel,
    String? comments,
    List<ZoneComment>? journal,
  }) =>
      RiskZone(
        meta: meta ?? this.meta,
        code: code,
        name: name,
        zoneType: zoneType,
        riskLevel: riskLevel ?? this.riskLevel,
        status: status ?? this.status,
        coordinateSystem: coordinateSystem,
        geometry: geometry,
        polygon: polygon,
        corridorRoute: corridorRoute,
        bufferMeters: bufferMeters,
        drillingProhibited: drillingProhibited,
        relatedNetworkIds: relatedNetworkIds,
        comments: comments ?? this.comments,
        journal: journal ?? this.journal,
      );
}
