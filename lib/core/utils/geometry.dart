import 'dart:math' as math;

import '../../models/geo.dart';
import '../../models/site_drawing.dart';

/// Length of a polyline: metres in the local frame, great-circle metres in
/// WGS84 (x = longitude, y = latitude).
double routeLengthMeters(List<RoutePoint> pts, CoordinateSystem system) {
  var total = 0.0;
  for (var i = 1; i < pts.length; i++) {
    total += system == CoordinateSystem.localSite
        ? _dist(pts[i - 1].x, pts[i - 1].y, pts[i].x, pts[i].y)
        : haversineMeters(pts[i - 1].y, pts[i - 1].x, pts[i].y, pts[i].x);
  }
  return total;
}

double haversineMeters(double lat1, double lon1, double lat2, double lon2) {
  const r = 6371000.0;
  double rad(double d) => d * math.pi / 180;
  final dLat = rad(lat2 - lat1), dLon = rad(lon2 - lon1);
  final a = math.pow(math.sin(dLat / 2), 2) +
      math.cos(rad(lat1)) * math.cos(rad(lat2)) * math.pow(math.sin(dLon / 2), 2);
  return 2 * r * math.asin(math.sqrt(a));
}

double _dist(double ax, double ay, double bx, double by) => math.sqrt((bx - ax) * (bx - ax) + (by - ay) * (by - ay));

/// Distance from point p to segment ab.
double distanceToSegment(double px, double py, double ax, double ay, double bx, double by) {
  final dx = bx - ax, dy = by - ay;
  final len2 = dx * dx + dy * dy;
  if (len2 == 0) return _dist(px, py, ax, ay);
  final t = (((px - ax) * dx + (py - ay) * dy) / len2).clamp(0.0, 1.0);
  return _dist(px, py, ax + t * dx, ay + t * dy);
}

/// Similarity transform (scale, rotation, translation) from drawing pixels
/// to local metres, solved from the two calibration points. Pixel y points
/// down while local y points up, so pixels are flipped before solving.
class DrawingTransform {
  DrawingTransform._(this.ar, this.ai, this.br, this.bi);

  /// local = a * p + b, with complex numbers and p = (x, -y).
  final double ar, ai, br, bi;

  factory DrawingTransform.fromCalibration(DrawingCalibration c) {
    final p1r = c.imageA.x, p1i = -c.imageA.y, p2r = c.imageB.x, p2i = -c.imageB.y;
    final dpr = p2r - p1r, dpi = p2i - p1i;
    final dlr = c.localB.x - c.localA.x, dli = c.localB.y - c.localA.y;
    final den = dpr * dpr + dpi * dpi;
    if (den == 0) throw ArgumentError('Calibration points are identical');
    final ar = (dlr * dpr + dli * dpi) / den, ai = (dli * dpr - dlr * dpi) / den;
    final br = c.localA.x - (ar * p1r - ai * p1i), bi = c.localA.y - (ar * p1i + ai * p1r);
    return DrawingTransform._(ar, ai, br, bi);
  }

  /// Metres per pixel.
  double get scale => math.sqrt(ar * ar + ai * ai);

  /// Rotation of the drawing, degrees counter-clockwise.
  double get rotationDeg => math.atan2(ai, ar) * 180 / math.pi;

  RoutePoint toLocal(double px, double py) {
    final pr = px, pi = -py;
    return RoutePoint(ar * pr - ai * pi + br, ar * pi + ai * pr + bi);
  }
}

/// Ray-casting point-in-polygon test.
bool pointInPolygon(RoutePoint p, List<RoutePoint> poly) {
  var inside = false;
  for (var i = 0, j = poly.length - 1; i < poly.length; j = i++) {
    final a = poly[i], b = poly[j];
    if ((a.y > p.y) != (b.y > p.y) && p.x < (b.x - a.x) * (p.y - a.y) / (b.y - a.y) + a.x) inside = !inside;
  }
  return inside;
}

/// Shortest distance (metres, local frame) from [p] to a polyline.
double distanceToPolyline(RoutePoint p, List<RoutePoint> line) {
  if (line.isEmpty) return double.infinity;
  if (line.length == 1) return _dist(p.x, p.y, line.first.x, line.first.y);
  var best = double.infinity;
  for (var i = 1; i < line.length; i++) {
    best = math.min(best, distanceToSegment(p.x, p.y, line[i - 1].x, line[i - 1].y, line[i].x, line[i].y));
  }
  return best;
}
