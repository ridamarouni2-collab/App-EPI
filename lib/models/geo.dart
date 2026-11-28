import 'firestore_fields.dart';

/// GPS fix captured by the device, with its reported accuracy. Optional
/// everywhere: indoors there is often no usable GPS.
class GeoPosition {
  const GeoPosition({
    required this.latitude,
    required this.longitude,
    this.accuracyMeters,
    this.altitudeMeters,
  });

  final double latitude;
  final double longitude;
  final double? accuracyMeters;
  final double? altitudeMeters;

  Map<String, Object?> toMap() => {
        'latitude': latitude,
        'longitude': longitude,
        'accuracy_m': accuracyMeters,
        'altitude_m': altitudeMeters,
      };

  static GeoPosition? fromMap(Object? raw) {
    final m = Fields.map(raw);
    final lat = Fields.doubleOrNull(m['latitude']);
    final lng = Fields.doubleOrNull(m['longitude']);
    if (lat == null || lng == null) return null;
    return GeoPosition(
      latitude: lat,
      longitude: lng,
      accuracyMeters: Fields.doubleOrNull(m['accuracy_m']),
      altitudeMeters: Fields.doubleOrNull(m['altitude_m']),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is GeoPosition &&
      other.latitude == latitude &&
      other.longitude == longitude &&
      other.accuracyMeters == accuracyMeters &&
      other.altitudeMeters == altitudeMeters;

  @override
  int get hashCode => Object.hash(latitude, longitude, accuracyMeters, altitudeMeters);
}

/// Coordinate frame of a route / zone geometry.
enum CoordinateSystem {
  /// WGS84: x = longitude, y = latitude (outdoor, Google Maps).
  wgs84,

  /// Local site frame in metres from the site's reference origin (indoor).
  localSite,
}

class RoutePoint {
  const RoutePoint(this.x, this.y);

  final double x;
  final double y;

  Map<String, Object?> toMap() => {'x': x, 'y': y};

  static RoutePoint? fromMap(Map<String, Object?> m) {
    final x = Fields.doubleOrNull(m['x']);
    final y = Fields.doubleOrNull(m['y']);
    return x == null || y == null ? null : RoutePoint(x, y);
  }

  static List<RoutePoint> listFrom(Object? raw) =>
      Fields.maps(raw).map(fromMap).whereType<RoutePoint>().toList(growable: false);

  @override
  bool operator ==(Object other) => other is RoutePoint && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);
}
