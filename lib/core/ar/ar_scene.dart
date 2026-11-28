import 'dart:math' as math;

import 'package:vector_math/vector_math_64.dart';

import '../../models/geo.dart';
import '../../models/pipe_network.dart';
import '../../models/risk_zone.dart';
import '../../models/verification_status.dart';

/// A reference point of the local map matched with the AR world position
/// the user tapped on the floor.
class ArAnchorPair {
  const ArAnchorPair(this.local, this.world);
  final RoutePoint local;

  /// AR world coordinates in metres (y up, ARKit convention).
  final Vector3 world;
}

/// Horizontal similarity transform (scale, rotation, translation) from local
/// map metres to the AR floor, solved by least squares (2D Umeyama) from two
/// or more anchors. Local (x east, y north) maps to AR (X, -Z) so handedness
/// is preserved when seen from above.
class ArAlignment {
  ArAlignment._(this._ar, this._ai, this._tx, this._tz, this.floorY, this.rmsErrorMeters, this.anchorCount);

  final double _ar, _ai, _tx, _tz;

  /// Mean height of the tapped floor points.
  final double floorY;

  /// Root-mean-square distance between the anchors and their transformed
  /// local points: the alignment quality shown to the user.
  final double rmsErrorMeters;
  final int anchorCount;

  /// Scale factor (should stay close to 1: local metres are real metres).
  double get scale => math.sqrt(_ar * _ar + _ai * _ai);

  factory ArAlignment.solve(List<ArAnchorPair> pairs) {
    if (pairs.length < 2) throw ArgumentError('At least 2 anchors are required');
    final n = pairs.length;
    // Points as complex numbers: p = local, q = (X, -Z).
    var pmr = 0.0, pmi = 0.0, qmr = 0.0, qmi = 0.0, fy = 0.0;
    for (final a in pairs) {
      pmr += a.local.x;
      pmi += a.local.y;
      qmr += a.world.x;
      qmi += -a.world.z;
      fy += a.world.y;
    }
    pmr /= n;
    pmi /= n;
    qmr /= n;
    qmi /= n;
    var numR = 0.0, numI = 0.0, den = 0.0;
    for (final a in pairs) {
      final pr = a.local.x - pmr, pi = a.local.y - pmi;
      final qr = a.world.x - qmr, qi = -a.world.z - qmi;
      // sum q * conj(p)
      numR += qr * pr + qi * pi;
      numI += qi * pr - qr * pi;
      den += pr * pr + pi * pi;
    }
    if (den < 1e-9) throw ArgumentError('Anchors are at the same local position');
    final ar = numR / den, ai = numI / den;
    final tx = qmr - (ar * pmr - ai * pmi);
    final tzNeg = qmi - (ar * pmi + ai * pmr);
    var sq = 0.0;
    final provisional = ArAlignment._(ar, ai, tx, -tzNeg, fy / n, 0, n);
    for (final a in pairs) {
      final w = provisional.toWorld(a.local);
      sq += math.pow(w.x - a.world.x, 2) + math.pow(w.z - a.world.z, 2);
    }
    return ArAlignment._(ar, ai, tx, -tzNeg, fy / n, math.sqrt(sq / n), n);
  }

  /// Local point → AR world point on the floor (+ [heightOffset]).
  Vector3 toWorld(RoutePoint p, {double heightOffset = 0}) {
    final qr = _ar * p.x - _ai * p.y + _tx;
    final qi = _ar * p.y + _ai * p.x - _tz;
    return Vector3(qr, floorY + heightOffset, -qi);
  }

  /// AR world point → local map point (for markers placed in AR).
  RoutePoint toLocal(Vector3 w) {
    final qr = w.x - _tx, qi = -w.z + _tz;
    final den = _ar * _ar + _ai * _ai;
    return RoutePoint((qr * _ar + qi * _ai) / den, (qi * _ar - qr * _ai) / den);
  }
}

/// Colour role of an overlay, as required by the specification.
enum ArOverlayKind {
  /// Suspected / estimated route — orange.
  estimated,

  /// Imported from documentation — blue.
  documented,

  /// Physically verified — green.
  verified,

  /// High-risk / no-drill area — red.
  risk,
}

/// A cylinder (tube) between two world points.
class ArTube {
  const ArTube({required this.kind, required this.from, required this.to, required this.radius, this.label});
  final ArOverlayKind kind;
  final Vector3 from;
  final Vector3 to;
  final double radius;
  final String? label;

  double get length => (to - from).length;

  /// Transformation of a unit-axis cylinder (SceneKit cylinders are along +Y):
  /// translate to the midpoint and rotate +Y onto the segment direction.
  Matrix4 get transform {
    final dir = to - from;
    final q = dir.length < 1e-9 ? Quaternion.identity() : Quaternion.fromTwoVectors(Vector3(0, 1, 0), dir.normalized());
    return Matrix4.compose((from + to) * 0.5, q, Vector3.all(1));
  }
}

class ArScene {
  const ArScene(this.tubes);
  final List<ArTube> tubes;
}

ArOverlayKind kindFor(VerificationStatus s) => switch (s) {
      VerificationStatus.suspected => ArOverlayKind.estimated,
      VerificationStatus.documented => ArOverlayKind.documented,
      VerificationStatus.physicallyVerified => ArOverlayKind.verified,
      VerificationStatus.rejected => throw ArgumentError('Rejected routes are not displayed'),
    };

/// Builds the overlay: each run of each route coloured by its own evidence
/// (segment statuses override the network), open zones outlined in red.
/// Rejected runs are omitted. Overlays float [lift] metres above the floor
/// so they are not hidden by the detected plane.
ArScene buildArScene({
  required ArAlignment alignment,
  required List<PipeNetwork> networks,
  required Map<String, List<VerificationStatus>> runStatuses,
  required List<RiskZone> zones,
  double lift = 0.02,
}) {
  final tubes = <ArTube>[];
  Vector3 w(RoutePoint p) => alignment.toWorld(p, heightOffset: lift);
  for (final n in networks) {
    if (n.coordinateSystem != CoordinateSystem.localSite) continue;
    final pts = n.routeCoordinates;
    final statuses = runStatuses[n.meta.id] ?? const [];
    for (var i = 0; i + 1 < pts.length; i++) {
      final s = i < statuses.length ? statuses[i] : n.verificationStatus;
      if (s == VerificationStatus.rejected) continue;
      tubes.add(ArTube(kind: kindFor(s), from: w(pts[i]), to: w(pts[i + 1]), radius: 0.03, label: i == 0 ? n.pipeId : null));
    }
  }
  for (final z in zones) {
    if (!z.isOpen || z.coordinateSystem != CoordinateSystem.localSite) continue;
    final outline = switch (z.geometry) {
      ZoneGeometry.polygon => [...z.polygon, if (z.polygon.isNotEmpty) z.polygon.first],
      ZoneGeometry.corridor => const <RoutePoint>[],
    };
    for (var i = 0; i + 1 < outline.length; i++) {
      tubes.add(ArTube(kind: ArOverlayKind.risk, from: w(outline[i]), to: w(outline[i + 1]), radius: 0.02, label: i == 0 ? z.code : null));
    }
    if (z.geometry == ZoneGeometry.corridor) {
      // Both edges of the corridor, offset by ±buffer.
      for (final side in [1.0, -1.0]) {
        final r = z.corridorRoute;
        for (var i = 0; i + 1 < r.length; i++) {
          final dx = r[i + 1].x - r[i].x, dy = r[i + 1].y - r[i].y;
          final len = math.sqrt(dx * dx + dy * dy);
          if (len == 0) continue;
          final ox = -dy / len * (z.bufferMeters ?? 0) * side, oy = dx / len * (z.bufferMeters ?? 0) * side;
          tubes.add(ArTube(
            kind: ArOverlayKind.risk,
            from: w(RoutePoint(r[i].x + ox, r[i].y + oy)),
            to: w(RoutePoint(r[i + 1].x + ox, r[i + 1].y + oy)),
            radius: 0.015,
            label: i == 0 && side > 0 ? z.code : null,
          ));
        }
      }
    }
  }
  return ArScene(tubes);
}
