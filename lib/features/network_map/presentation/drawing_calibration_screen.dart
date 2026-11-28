import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/utils/geometry.dart';
import '../../../core/utils/l10n_extensions.dart';
import '../../../core/widgets/notice_banner.dart';
import '../../../core/widgets/text_fields_dialog.dart';
import '../../../models/geo.dart';
import '../../../models/site_drawing.dart';
import '../application/network_service.dart';
import 'network_map_screen.dart' show drawingImageProvider;

/// Places a drawing on the local grid from two points of known coordinates.
class DrawingCalibrationScreen extends ConsumerStatefulWidget {
  const DrawingCalibrationScreen({super.key, required this.siteId, required this.drawingId});

  final String siteId;
  final String drawingId;

  @override
  ConsumerState<DrawingCalibrationScreen> createState() => _DrawingCalibrationScreenState();
}

class _DrawingCalibrationScreenState extends ConsumerState<DrawingCalibrationScreen> {
  final List<(RoutePoint image, RoutePoint local)> _pairs = [];
  bool _saving = false;
  String? _error;

  static const minRealDistance = 1.0;

  Future<void> _tap(SiteDrawing d, Offset pos, Size shown) async {
    if (_pairs.length >= 2) return;
    final l10n = context.l10n;
    final px = RoutePoint(pos.dx * d.widthPx / shown.width, pos.dy * d.heightPx / shown.height);
    final values = await showTextFieldsDialog(
      context,
      title: l10n.calibrationPointN(_pairs.length + 1),
      intro: l10n.calibrationPointHelp,
      okKey: const Key('calib.ok'),
      fields: const [
        DialogField('X (m)', key: Key('calib.x'), number: true, required: true),
        DialogField('Y (m)', key: Key('calib.y'), number: true, required: true),
      ],
    );
    if (values == null || !mounted) return;
    final lx = parseNumber(values[0]), ly = parseNumber(values[1]);
    if (lx == null || ly == null) return;
    setState(() {
      _pairs.add((px, RoutePoint(lx, ly)));
      _error = null;
    });
  }

  DrawingCalibration? get _calibration => _pairs.length == 2
      ? DrawingCalibration(imageA: _pairs[0].$1, localA: _pairs[0].$2, imageB: _pairs[1].$1, localB: _pairs[1].$2)
      : null;

  Future<void> _save(SiteDrawing d) async {
    final l10n = context.l10n;
    final c = _calibration!;
    final real = math.sqrt(math.pow(c.localB.x - c.localA.x, 2) + math.pow(c.localB.y - c.localA.y, 2));
    if (real < minRealDistance || c.imageA == c.imageB) {
      setState(() => _error = l10n.valCalibrationTooClose);
      return;
    }
    setState(() => _saving = true);
    try {
      await ref.read(networkServiceProvider).calibrate(d, c);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.calibrationSaved)));
        context.pop();
      }
    } catch (e) {
      if (mounted) setState(() => _error = errorMessage(l10n, e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final drawing = (ref.watch(siteDrawingsProvider(widget.siteId)).value ?? const <SiteDrawing>[])
        .where((d) => d.meta.id == widget.drawingId)
        .firstOrNull;
    if (drawing == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final image = ref.watch(drawingImageProvider(drawing.storagePath));
    final c = _calibration;
    final t = c == null || c.imageA == c.imageB ? null : DrawingTransform.fromCalibration(c);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.calibrateDrawingTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(drawing.auditLabel, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 6),
          NoticeBanner(kind: NoticeKind.info, message: l10n.calibrationHelp),
          const SizedBox(height: 12),
          AspectRatio(
            aspectRatio: drawing.widthPx / drawing.heightPx,
            child: LayoutBuilder(builder: (context, box) {
              final shown = Size(box.maxWidth, box.maxHeight);
              return GestureDetector(
                key: const Key('calib.canvas'),
                onTapUp: (d) => _tap(drawing, d.localPosition, shown),
                child: Stack(fit: StackFit.expand, children: [
                  image.when(
                    data: (img) => RawImage(image: img, fit: BoxFit.fill),
                    loading: () => const Center(child: CircularProgressIndicator()),
                    error: (e, _) => Center(child: Text(errorMessage(l10n, e))),
                  ),
                  for (final (i, p) in _pairs.indexed)
                    Positioned(
                      left: p.$1.x * shown.width / drawing.widthPx - 12,
                      top: p.$1.y * shown.height / drawing.heightPx - 12,
                      child: CircleAvatar(
                        radius: 12,
                        backgroundColor: AppColors.orange,
                        child: Text(i == 0 ? 'A' : 'B', style: const TextStyle(color: Colors.white, fontSize: 12)),
                      ),
                    ),
                ]),
              );
            }),
          ),
          const SizedBox(height: 12),
          for (final (i, p) in _pairs.indexed)
            Text('${i == 0 ? 'A' : 'B'} : px (${p.$1.x.round()}, ${p.$1.y.round()}) → (${p.$2.x} m ; ${p.$2.y} m)',
                textDirection: TextDirection.ltr),
          if (t != null)
            Text(
              l10n.calibrationResult((1 / t.scale).toStringAsFixed(1), t.rotationDeg.toStringAsFixed(1)),
              key: const Key('calib.result'),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          if (_error != null) ...[const SizedBox(height: 8), NoticeBanner(kind: NoticeKind.danger, message: _error!)],
          const SizedBox(height: 12),
          Row(children: [
            TextButton(onPressed: _pairs.isEmpty ? null : () => setState(() => _pairs.clear()), child: Text(l10n.clearAll)),
            const Spacer(),
            FilledButton(
              key: const Key('calib.save'),
              style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
              onPressed: c == null || _saving ? null : () => _save(drawing),
              child: Text(l10n.save),
            ),
          ]),
        ],
      ),
    );
  }
}
