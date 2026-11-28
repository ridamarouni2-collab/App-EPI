import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/utils/geometry.dart';
import '../../../core/widgets/status_chip.dart';
import '../../../models/geo.dart';
import '../../../models/map_reference.dart';
import '../../../models/pipe_network.dart';
import '../../../models/risk_zone.dart';
import '../../hse_risk/presentation/hse_widgets.dart' show RiskLevelColor;
import '../../../models/site_drawing.dart';
import '../../../models/verification_status.dart';
import '../application/network_service.dart';

/// World rectangle in local metres (y up) and its pixel scale.
class MapFrame {
  MapFrame(this.minX, this.minY, this.maxX, this.maxY, {this.ppm = 20});

  final double minX, minY, maxX, maxY;

  /// Canvas pixels per metre (before zoom).
  final double ppm;

  double get widthPx => (maxX - minX) * ppm;
  double get heightPx => (maxY - minY) * ppm;

  Offset toCanvas(RoutePoint p) => Offset((p.x - minX) * ppm, (maxY - p.y) * ppm);

  RoutePoint toLocal(Offset o) => RoutePoint(minX + o.dx / ppm, maxY - o.dy / ppm);

  /// Bounds around all content, padded, at least [minSize] metres wide.
  factory MapFrame.around(Iterable<RoutePoint> pts, {double pad = 5, double minSize = 30}) {
    var minX = 0.0, minY = 0.0, maxX = 0.0, maxY = 0.0; // origin always visible
    for (final p in pts) {
      minX = math.min(minX, p.x);
      maxX = math.max(maxX, p.x);
      minY = math.min(minY, p.y);
      maxY = math.max(maxY, p.y);
    }
    final cx = (minX + maxX) / 2, cy = (minY + maxY) / 2;
    final w = math.max(minSize, maxX - minX + 2 * pad), h = math.max(minSize, maxY - minY + 2 * pad);
    // Keep the canvas reasonable on very large sites.
    final ppm = math.min(20.0, 6000 / math.max(w, h));
    return MapFrame(cx - w / 2, cy - h / 2, cx + w / 2, cy + h / 2, ppm: ppm);
  }
}

class DrawingLayer {
  const DrawingLayer(this.drawing, this.image);
  final SiteDrawing drawing;
  final ui.Image image;
}

class MapLayers {
  const MapLayers({this.drawing = true, this.references = true, this.rejected = true, this.zones = true});
  final bool drawing;
  final bool references;
  final bool rejected;
  final bool zones;

  MapLayers copyWith({bool? drawing, bool? references, bool? rejected, bool? zones}) => MapLayers(
        drawing: drawing ?? this.drawing,
        references: references ?? this.references,
        rejected: rejected ?? this.rejected,
        zones: zones ?? this.zones,
      );
}

class LocalMapPainter extends CustomPainter {
  LocalMapPainter({
    required this.frame,
    required this.networks,
    required this.evidence,
    required this.references,
    required this.layers,
    required this.dark,
    required this.labels,
    this.zones = const [],
    this.drillPoint,
    this.draftClosed = false,
    this.drawing,
    this.selectedNetworkId,
    this.selectedSegment,
    this.draft,
  });

  final MapFrame frame;
  final List<PipeNetwork> networks;
  final Map<String, List<SegmentEvidence>> evidence;
  final List<MapReference> references;
  final DrawingLayer? drawing;
  final MapLayers layers;
  final bool dark;
  final String? selectedNetworkId;
  final int? selectedSegment;
  final List<RoutePoint>? draft;

  /// Open risk zones (red overlays).
  final List<RiskZone> zones;

  /// Last checked drilling point, if any.
  final RoutePoint? drillPoint;

  /// Draw the draft as a closed polygon (zone drawing).
  final bool draftClosed;

  /// Localized marker labels: (start, end).
  final (String, String) labels;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = dark ? const Color(0xFF0E1C2C) : Colors.white);
    _grid(canvas, size);

    final d = drawing;
    if (layers.drawing && d != null && d.drawing.calibration != null) {
      final m = drawingMatrix(frame, DrawingTransform.fromCalibration(d.drawing.calibration!));
      canvas
        ..save()
        ..transform(m)
        ..drawImage(d.image, Offset.zero, Paint()..color = Colors.white.withValues(alpha: 0.55))
        ..restore();
    }

    if (layers.zones) {
      for (final z in zones) {
        if (z.isOpen) _zone(canvas, z);
      }
    }
    _origin(canvas);
    if (layers.references) {
      for (final r in references) {
        _reference(canvas, r);
      }
    }
    for (final n in networks) {
      if (!layers.rejected && n.verificationStatus == VerificationStatus.rejected) continue;
      _network(canvas, n, evidence[n.meta.id] ?? const []);
    }
    final dr = draft;
    if (dr != null && dr.isNotEmpty) _draft(canvas, dr);
    final dp = drillPoint;
    if (dp != null) {
      final c = frame.toCanvas(dp);
      final p = Paint()
        ..color = Colors.black
        ..strokeWidth = 2.5;
      canvas
        ..drawCircle(c, 9, Paint()..color = Colors.white)
        ..drawCircle(c, 9, p..style = PaintingStyle.stroke)
        ..drawLine(c.translate(-14, 0), c.translate(14, 0), p)
        ..drawLine(c.translate(0, -14), c.translate(0, 14), p);
    }
  }

  void _zone(Canvas canvas, RiskZone z) {
    final color = z.riskLevel.color;
    switch (z.geometry) {
      case ZoneGeometry.polygon:
        if (z.polygon.length < 3) return;
        final path = Path()..addPolygon([for (final p in z.polygon) frame.toCanvas(p)], true);
        canvas
          ..drawPath(path, Paint()..color = color.withValues(alpha: 0.22))
          ..drawPath(path, Paint()
            ..color = color
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.5);
        _text(canvas, z.code, frame.toCanvas(z.polygon.first).translate(4, 4), 11, color, bold: true);
      case ZoneGeometry.corridor:
        final pts = z.corridorRoute;
        if (pts.length < 2) return;
        final path = Path()..moveTo(frame.toCanvas(pts.first).dx, frame.toCanvas(pts.first).dy);
        for (final p in pts.skip(1)) {
          final c = frame.toCanvas(p);
          path.lineTo(c.dx, c.dy);
        }
        // Width = 2 × buffer: every point painted is within the buffer.
        canvas.drawPath(path, Paint()
          ..color = color.withValues(alpha: 0.20)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2 * (z.bufferMeters ?? 0) * frame.ppm
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round);
        _text(canvas, z.code, frame.toCanvas(pts.first).translate(6, 8), 11, color, bold: true);
    }
  }

  void _grid(Canvas canvas, Size size) {
    final minor = Paint()..color = (dark ? Colors.white : AppColors.navy).withValues(alpha: 0.06);
    final major = Paint()..color = (dark ? Colors.white : AppColors.navy).withValues(alpha: 0.16);
    final step = frame.ppm < 6 ? 5 : 1;
    for (var x = frame.minX.ceil(); x <= frame.maxX; x++) {
      if (x % step != 0) continue;
      final cx = (x - frame.minX) * frame.ppm;
      canvas.drawLine(Offset(cx, 0), Offset(cx, size.height), x % 5 == 0 ? major : minor);
      if (x % 10 == 0) _text(canvas, '$x m', Offset(cx + 2, 2), 9, major.color.withValues(alpha: 0.8));
    }
    for (var y = frame.minY.ceil(); y <= frame.maxY; y++) {
      if (y % step != 0) continue;
      final cy = (frame.maxY - y) * frame.ppm;
      canvas.drawLine(Offset(0, cy), Offset(size.width, cy), y % 5 == 0 ? major : minor);
      if (y % 10 == 0) _text(canvas, '$y m', Offset(2, cy + 2), 9, major.color.withValues(alpha: 0.8));
    }
  }

  void _origin(Canvas canvas) {
    final o = frame.toCanvas(const RoutePoint(0, 0));
    final p = Paint()
      ..color = AppColors.navyLight
      ..strokeWidth = 2;
    canvas
      ..drawLine(o.translate(-10, 0), o.translate(10, 0), p)
      ..drawLine(o.translate(0, -10), o.translate(0, 10), p);
    _text(canvas, '0,0', o.translate(4, 4), 10, dark ? Colors.white70 : AppColors.navy);
  }

  void _reference(Canvas canvas, MapReference r) {
    final c = frame.toCanvas(r.point);
    final path = Path()
      ..moveTo(c.dx, c.dy - 8)
      ..lineTo(c.dx + 7, c.dy + 5)
      ..lineTo(c.dx - 7, c.dy + 5)
      ..close();
    canvas.drawPath(path, Paint()..color = dark ? Colors.white : AppColors.navy);
    _text(canvas, r.name, c.translate(9, -6), 11, dark ? Colors.white : AppColors.navy, bold: true);
  }

  void _network(Canvas canvas, PipeNetwork n, List<SegmentEvidence> ev) {
    final pts = n.routeCoordinates;
    if (pts.length < 2) return;
    final selected = n.meta.id == selectedNetworkId;
    for (var i = 0; i + 1 < pts.length; i++) {
      final status = i < ev.length ? ev[i].status : n.verificationStatus;
      final a = frame.toCanvas(pts[i]), b = frame.toCanvas(pts[i + 1]);
      final width = selected ? 6.0 : 4.0;
      if (selected && selectedSegment == i) {
        canvas.drawLine(a, b, Paint()
          ..color = Colors.black.withValues(alpha: 0.35)
          ..strokeWidth = width + 8
          ..strokeCap = StrokeCap.round);
      }
      final paint = Paint()
        ..color = status.color
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round;
      if (status == VerificationStatus.rejected) {
        _dashedLine(canvas, a, b, paint);
      } else {
        canvas.drawLine(a, b, paint);
      }
    }
    if (selected) {
      for (final p in pts) {
        canvas.drawCircle(frame.toCanvas(p), 4, Paint()..color = Colors.white);
        canvas.drawCircle(frame.toCanvas(p), 4, Paint()
          ..color = AppColors.navy
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2);
      }
    }
    _endpoint(canvas, frame.toCanvas(pts.first), n.startLabel ?? labels.$1, AppColors.navy);
    _endpoint(canvas, frame.toCanvas(pts.last), n.endLabel ?? labels.$2, AppColors.navyLight);
    final mid = frame.toCanvas(pts[pts.length ~/ 2]);
    _text(canvas, n.pipeId, mid.translate(6, -16), 11, dark ? Colors.white : AppColors.navy, bold: true);
  }

  void _endpoint(Canvas canvas, Offset c, String label, Color color) {
    canvas.drawCircle(c, 6, Paint()..color = color);
    canvas.drawCircle(c, 6, Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2);
    _text(canvas, label, c.translate(8, 4), 10, dark ? Colors.white70 : AppColors.navy);
  }

  void _draft(Canvas canvas, List<RoutePoint> pts) {
    final p = Paint()
      ..color = draftClosed ? AppColors.red : AppColors.orange
      ..strokeWidth = 3;
    for (var i = 0; i + 1 < pts.length; i++) {
      _dashedLine(canvas, frame.toCanvas(pts[i]), frame.toCanvas(pts[i + 1]), p);
    }
    if (draftClosed && pts.length >= 3) _dashedLine(canvas, frame.toCanvas(pts.last), frame.toCanvas(pts.first), p);
    for (final pt in pts) {
      canvas.drawCircle(frame.toCanvas(pt), 5, Paint()..color = AppColors.orange);
    }
  }

  void _dashedLine(Canvas canvas, Offset a, Offset b, Paint p) {
    final len = (b - a).distance;
    if (len == 0) return;
    final dir = (b - a) / len;
    for (var d = 0.0; d < len; d += 14) {
      canvas.drawLine(a + dir * d, a + dir * math.min(d + 8, len), p);
    }
  }

  void _text(Canvas canvas, String t, Offset at, double size, Color color, {bool bold = false}) {
    final tp = TextPainter(
      text: TextSpan(text: t, style: TextStyle(fontSize: size, color: color, fontWeight: bold ? FontWeight.w700 : null)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, at);
  }

  @override
  bool shouldRepaint(LocalMapPainter old) => true;
}

/// Column-major matrix placing drawing pixels on the canvas: composition of
/// the calibration (pixels → local metres) and the frame (metres → canvas).
Float64List drawingMatrix(MapFrame frame, DrawingTransform t) {
  final ppm = frame.ppm;
  return Float64List.fromList([
    t.ar * ppm, -t.ai * ppm, 0, 0, //
    t.ai * ppm, t.ar * ppm, 0, 0,
    0, 0, 1, 0,
    (t.br - frame.minX) * ppm, (frame.maxY - t.bi) * ppm, 0, 1,
  ]);
}

/// Hit test: index of the network (and run) nearest to [p] within [tolPx].
(String, int)? hitTestNetworks(MapFrame f, List<PipeNetwork> networks, Offset p, double tolPx) {
  (String, int)? best;
  var bestD = tolPx;
  for (final n in networks) {
    final pts = n.routeCoordinates;
    for (var i = 0; i + 1 < pts.length; i++) {
      final a = f.toCanvas(pts[i]), b = f.toCanvas(pts[i + 1]);
      final d = distanceToSegment(p.dx, p.dy, a.dx, a.dy, b.dx, b.dy);
      if (d <= bestD) {
        bestD = d;
        best = (n.meta.id, i);
      }
    }
  }
  return best;
}

/// Pan / zoom view of the local grid. Taps are reported in local metres.
class LocalMapView extends StatefulWidget {
  const LocalMapView({
    super.key,
    required this.frame,
    required this.painterBuilder,
    required this.onTap,
  });

  final MapFrame frame;
  final LocalMapPainter Function() painterBuilder;

  /// Called with the tapped local point, the canvas offset and the zoom.
  final void Function(RoutePoint local, Offset canvas, double zoom) onTap;

  @override
  State<LocalMapView> createState() => _LocalMapViewState();
}

class _LocalMapViewState extends State<LocalMapView> {
  final _controller = TransformationController();
  bool _centered = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final f = widget.frame;
      if (!_centered && box.maxWidth.isFinite) {
        // Fit the whole frame on first display.
        final s = math.min(box.maxWidth / f.widthPx, box.maxHeight / f.heightPx);
        _controller.value = Matrix4.identity()
          ..translateByDouble((box.maxWidth - f.widthPx * s) / 2, (box.maxHeight - f.heightPx * s) / 2, 0, 1)
          ..scaleByDouble(s, s, 1, 1);
        _centered = true;
      }
      return InteractiveViewer(
        transformationController: _controller,
        constrained: false,
        minScale: 0.05,
        maxScale: 12,
        boundaryMargin: const EdgeInsets.all(400),
        child: GestureDetector(
          key: const Key('map.canvas'),
          behavior: HitTestBehavior.opaque,
          onTapUp: (d) => widget.onTap(f.toLocal(d.localPosition), d.localPosition,
              _controller.value.getMaxScaleOnAxis()),
          child: CustomPaint(
            size: Size(f.widthPx, f.heightPx),
            painter: widget.painterBuilder(),
          ),
        ),
      );
    });
  }
}

/// Status colour legend (orange / blue / green / grey dashed).
class StatusLegend extends StatelessWidget {
  const StatusLegend({super.key, required this.labels});
  final Map<VerificationStatus, String> labels;

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final s in VerificationStatus.values)
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Container(width: 18, height: 4, color: s.color),
                  const SizedBox(width: 6),
                  Text(labels[s]!, style: Theme.of(context).textTheme.labelSmall),
                ]),
            ],
          ),
        ),
      );
}
