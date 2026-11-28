import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp, GeoPoint;

/// Helpers to read/write Firestore maps defensively.
///
/// Firestore field names are snake_case; enums are stored as snake_case
/// strings of their Dart names (e.g. `physicallyVerified` → `physically_verified`).
abstract final class Fields {
  static final _camel = RegExp('(?<=[a-z0-9])([A-Z])');

  static String enumWire(Enum e) =>
      e.name.replaceAllMapped(_camel, (m) => '_${m[1]}').toLowerCase();

  static T enumFrom<T extends Enum>(List<T> values, Object? wire, T fallback) {
    if (wire is! String) return fallback;
    for (final v in values) {
      if (enumWire(v) == wire) return v;
    }
    return fallback;
  }

  static T? enumOrNull<T extends Enum>(List<T> values, Object? wire) {
    if (wire is! String) return null;
    for (final v in values) {
      if (enumWire(v) == wire) return v;
    }
    return null;
  }

  static String string(Object? v, [String fallback = '']) => v is String ? v : fallback;
  static String? stringOrNull(Object? v) => v is String && v.isNotEmpty ? v : null;
  static double? doubleOrNull(Object? v) => v is num ? v.toDouble() : null;
  static int integer(Object? v, [int fallback = 0]) => v is num ? v.toInt() : fallback;
  static bool boolean(Object? v, [bool fallback = false]) => v is bool ? v : fallback;

  static DateTime? date(Object? v) => switch (v) {
        Timestamp t => t.toDate(),
        DateTime d => d,
        _ => null,
      };

  static Timestamp? timestamp(DateTime? d) => d == null ? null : Timestamp.fromDate(d);

  static List<String> strings(Object? v) =>
      v is List ? v.whereType<String>().toList(growable: false) : const [];

  static Map<String, Object?> map(Object? v) =>
      v is Map ? v.map((k, val) => MapEntry(k.toString(), val)) : const {};

  static List<Map<String, Object?>> maps(Object? v) =>
      v is List ? v.whereType<Map<Object?, Object?>>().map(map).toList(growable: false) : const [];

  static GeoPoint? geoPoint(Object? v) => v is GeoPoint ? v : null;
}
