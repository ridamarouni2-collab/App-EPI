import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../models/ai_observation.dart';

extension VisualIndicatorColor on VisualIndicator {
  Color get color => switch (this) {
        VisualIndicator.inspectionCover || VisualIndicator.manhole => AppColors.documentedBlue,
        VisualIndicator.concreteRepair => const Color(0xFF8E7CC3),
        VisualIndicator.surfaceCrack => AppColors.red,
        VisualIndicator.waterStain => const Color(0xFF00A3C4),
        VisualIndicator.pipeAccessPoint => AppColors.green,
        VisualIndicator.surfaceMarking => AppColors.orange,
      };

  IconData get icon => switch (this) {
        VisualIndicator.inspectionCover => Icons.radio_button_unchecked,
        VisualIndicator.manhole => Icons.grid_on,
        VisualIndicator.concreteRepair => Icons.crop_square,
        VisualIndicator.surfaceCrack => Icons.timeline,
        VisualIndicator.waterStain => Icons.water_drop_outlined,
        VisualIndicator.pipeAccessPoint => Icons.plumbing,
        VisualIndicator.surfaceMarking => Icons.format_paint_outlined,
      };
}

class OverlayBox {
  const OverlayBox(this.box, this.indicator, {this.label, this.dashed = false, this.dimmed = false});
  final NormRect box;
  final VisualIndicator indicator;
  final String? label;

  /// Dashed = proposal not yet saved.
  final bool dashed;

  /// Dimmed = dismissed observation.
  final bool dimmed;
}

/// Draws observation boxes over a photo laid out in its aspect ratio.
class ObservationOverlayPainter extends CustomPainter {
  ObservationOverlayPainter(this.boxes, {this.draft, this.textDirection = TextDirection.ltr});

  final List<OverlayBox> boxes;
  final Rect? draft;
  final TextDirection textDirection;

  @override
  void paint(Canvas canvas, Size size) {
    for (final b in boxes) {
      final rect = Rect.fromLTWH(b.box.x * size.width, b.box.y * size.height, b.box.w * size.width, b.box.h * size.height);
      final color = b.indicator.color.withValues(alpha: b.dimmed ? 0.35 : 1);
      final paint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5;
      canvas.drawRect(rect, Paint()
        ..color = Colors.black45
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.5);
      if (b.dashed) {
        _dashed(canvas, rect, paint);
      } else {
        canvas.drawRect(rect, paint);
      }
      if (b.label != null) {
        final tp = TextPainter(
          text: TextSpan(text: b.label, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
          textDirection: textDirection,
          maxLines: 1,
          ellipsis: '…',
        )..layout(maxWidth: size.width * 0.7);
        final top = rect.top - tp.height - 4 < 0 ? rect.top : rect.top - tp.height - 4;
        final bg = Rect.fromLTWH(rect.left, top, tp.width + 8, tp.height + 4);
        canvas.drawRect(bg, Paint()..color = color);
        tp.paint(canvas, bg.topLeft + const Offset(4, 2));
      }
    }
    if (draft != null) {
      _dashed(canvas, draft!, Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2);
    }
  }

  void _dashed(Canvas canvas, Rect r, Paint p) {
    final path = Path()..addRect(r);
    for (final ui.PathMetric m in path.computeMetrics()) {
      var d = 0.0;
      while (d < m.length) {
        canvas.drawPath(m.extractPath(d, d + 8), p);
        d += 14;
      }
    }
  }

  @override
  bool shouldRepaint(ObservationOverlayPainter old) => old.boxes != boxes || old.draft != draft;
}
