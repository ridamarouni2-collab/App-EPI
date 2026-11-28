import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../models/annotation.dart';

/// Draws vector annotations in a box that has the image's aspect ratio
/// (normalized point (x, y) maps to (x * width, y * height)).
class AnnotationPainter extends CustomPainter {
  AnnotationPainter(this.annotations, {this.textDirection = TextDirection.ltr});

  final List<Annotation> annotations;
  final TextDirection textDirection;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = (size.shortestSide * 0.008).clamp(2.0, 8.0);
    Offset at(NormPoint p) => Offset(p.x * size.width, p.y * size.height);

    for (final a in annotations) {
      final color = Color(a.color);
      final paint = Paint()
        ..color = color
        ..strokeWidth = stroke
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      // Dark halo keeps marks readable on any background.
      final halo = Paint()
        ..color = Colors.black.withValues(alpha: 0.45)
        ..strokeWidth = stroke + 3
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;

      switch (a.kind) {
        case AnnotationKind.freehand:
          final path = Path()..moveTo(at(a.points.first).dx, at(a.points.first).dy);
          for (final p in a.points.skip(1)) {
            path.lineTo(at(p).dx, at(p).dy);
          }
          canvas
            ..drawPath(path, halo)
            ..drawPath(path, paint);
        case AnnotationKind.arrow:
          if (a.points.length < 2) continue;
          final tail = at(a.points[0]);
          final head = at(a.points[1]);
          final angle = math.atan2(head.dy - tail.dy, head.dx - tail.dx);
          final len = stroke * 4 + size.shortestSide * 0.02;
          Offset wing(double da) =>
              head - Offset(math.cos(angle + da) * len, math.sin(angle + da) * len);
          for (final p in [halo, paint]) {
            canvas
              ..drawLine(tail, head, p)
              ..drawLine(head, wing(0.5), p)
              ..drawLine(head, wing(-0.5), p);
          }
        case AnnotationKind.circle:
          if (a.points.length < 2) continue;
          final c = at(a.points[0]);
          final r = (at(a.points[1]) - c).distance;
          canvas
            ..drawCircle(c, r, halo)
            ..drawCircle(c, r, paint);
        case AnnotationKind.label:
          final tp = TextPainter(
            text: TextSpan(
              text: a.text ?? '',
              style: TextStyle(
                color: Colors.white,
                fontSize: (size.shortestSide * 0.04).clamp(12.0, 28.0),
                fontWeight: FontWeight.w700,
              ),
            ),
            textDirection: textDirection,
            maxLines: 3,
          )..layout(maxWidth: size.width * 0.6);
          final anchor = at(a.points.first);
          final box = Rect.fromLTWH(anchor.dx, anchor.dy, tp.width + 12, tp.height + 8);
          final shifted = box.shift(Offset(
            math.min(0, size.width - box.right),
            math.min(0, size.height - box.bottom),
          ));
          canvas.drawRRect(
            RRect.fromRectAndRadius(shifted, const Radius.circular(6)),
            Paint()..color = color.withValues(alpha: 0.9),
          );
          tp.paint(canvas, shifted.topLeft + const Offset(6, 4));
      }
    }
  }

  @override
  bool shouldRepaint(AnnotationPainter old) => old.annotations != annotations;
}
