import 'dart:async';

import 'package:geolocator/geolocator.dart';

import '../../models/geo.dart';

/// Why no position is available. Reported to the user as-is: the app never
/// substitutes a guessed position.
enum LocationFailure { serviceDisabled, permissionDenied, permissionDeniedForever, timeout, unavailable }

class LocationFix {
  const LocationFix.success(GeoPosition this.position) : failure = null;
  const LocationFix.failed(LocationFailure this.failure) : position = null;

  final GeoPosition? position;
  final LocationFailure? failure;

  bool get hasPosition => position != null;
}

abstract class LocationService {
  /// Best-effort current position within [timeout].
  Future<LocationFix> currentFix({Duration timeout = const Duration(seconds: 8)});
}

class GeolocatorLocationService implements LocationService {
  const GeolocatorLocationService();

  @override
  Future<LocationFix> currentFix({Duration timeout = const Duration(seconds: 8)}) async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return const LocationFix.failed(LocationFailure.serviceDisabled);
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.deniedForever) {
        return const LocationFix.failed(LocationFailure.permissionDeniedForever);
      }
      if (permission == LocationPermission.denied) {
        return const LocationFix.failed(LocationFailure.permissionDenied);
      }
      final p = await Geolocator.getCurrentPosition(
        locationSettings: LocationSettings(accuracy: LocationAccuracy.high, timeLimit: timeout),
      );
      return LocationFix.success(GeoPosition(
        latitude: p.latitude,
        longitude: p.longitude,
        accuracyMeters: p.accuracy,
        altitudeMeters: p.altitude == 0 ? null : p.altitude,
      ));
    } on TimeoutException {
      return const LocationFix.failed(LocationFailure.timeout);
    } catch (_) {
      return const LocationFix.failed(LocationFailure.unavailable);
    }
  }
}
