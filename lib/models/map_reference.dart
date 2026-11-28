import 'firestore_fields.dart';
import 'geo.dart';
import 'record_meta.dart';

/// Named physical landmark with known local coordinates (column, wall
/// corner, valve...). Lets people orient themselves on the indoor grid.
class MapReference implements SiteRecord {
  const MapReference({
    required this.meta,
    required this.name,
    required this.point,
    this.description,
    this.position,
  });

  @override
  final RecordMeta meta;
  final String name;

  /// Local site coordinates in metres.
  final RoutePoint point;
  final String? description;

  /// Optional GPS fix taken at the landmark (outdoor only).
  final GeoPosition? position;

  @override
  String get auditLabel => name;

  @override
  List<String> validate() => [
        if (name.trim().isEmpty) 'name_required',
        if (point.x.abs() > 100000 || point.y.abs() > 100000) 'coordinates_out_of_range',
      ];

  @override
  Map<String, Object?> toFields() => {
        'name': name,
        'point': point.toMap(),
        'description': description,
        'position': position?.toMap(),
      };

  factory MapReference.fromMap(String id, Map<String, Object?> m) => MapReference(
        meta: RecordMeta.fromMap(id, m),
        name: Fields.string(m['name']),
        point: RoutePoint.fromMap(Fields.map(m['point'])) ?? const RoutePoint(0, 0),
        description: Fields.stringOrNull(m['description']),
        position: GeoPosition.fromMap(m['position']),
      );
}
