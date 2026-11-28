import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/status_chip.dart';
import '../../../models/geo.dart';
import '../../../models/pipe_network.dart';
import '../../../models/verification_status.dart';

/// Google Maps is enabled only when an API key has been configured for the
/// build (see docs/GOOGLE_MAPS_SETUP.md); the key itself is never committed.
abstract final class GoogleMapsConfig {
  static const enabled = bool.fromEnvironment('GOOGLE_MAPS_ENABLED');
}

/// Outdoor map (WGS84): routes as coloured polylines, taps add vertices.
class GpsMapView extends StatelessWidget {
  const GpsMapView({
    super.key,
    required this.networks,
    required this.draft,
    required this.selectedNetworkId,
    required this.onTap,
    required this.onSelect,
    this.initial,
  });

  final List<PipeNetwork> networks;
  final List<RoutePoint>? draft;
  final String? selectedNetworkId;
  final void Function(RoutePoint wgs84) onTap;
  final void Function(String networkId) onSelect;
  final GeoPosition? initial;

  static LatLng _ll(RoutePoint p) => LatLng(p.y, p.x);

  @override
  Widget build(BuildContext context) {
    final lines = <Polyline>{
      for (final n in networks)
        if (n.routeCoordinates.length >= 2)
          Polyline(
            polylineId: PolylineId(n.meta.id),
            points: n.routeCoordinates.map(_ll).toList(),
            color: n.verificationStatus.color,
            width: n.meta.id == selectedNetworkId ? 8 : 5,
            patterns: n.verificationStatus == VerificationStatus.rejected
                ? [PatternItem.dash(20), PatternItem.gap(12)]
                : const [],
            consumeTapEvents: true,
            onTap: () => onSelect(n.meta.id),
          ),
      if (draft != null && draft!.length >= 2)
        Polyline(
          polylineId: const PolylineId('draft'),
          points: draft!.map(_ll).toList(),
          color: Colors.orange,
          width: 4,
          patterns: [PatternItem.dash(16), PatternItem.gap(10)],
        ),
    };
    final first = networks.expand((n) => n.routeCoordinates).firstOrNull;
    final start = initial != null
        ? LatLng(initial!.latitude, initial!.longitude)
        : first != null
            ? _ll(first)
            : const LatLng(0, 0);
    return GoogleMap(
      initialCameraPosition: CameraPosition(target: start, zoom: initial != null || first != null ? 18 : 2),
      polylines: lines,
      markers: {
        for (final (i, p) in (draft ?? const <RoutePoint>[]).indexed)
          Marker(markerId: MarkerId('d$i'), position: _ll(p)),
      },
      myLocationEnabled: true,
      onTap: (ll) => onTap(RoutePoint(ll.longitude, ll.latitude)),
    );
  }
}
