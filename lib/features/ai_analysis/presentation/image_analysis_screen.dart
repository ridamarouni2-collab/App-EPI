import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/utils/l10n_extensions.dart';
import '../../../core/vision/visual_analyzer.dart';
import '../../../core/widgets/notice_banner.dart';
import '../../../models/ai_observation.dart';
import '../../../models/scan_image.dart';
import '../../scanner/application/scan_providers.dart';
import '../../scanner/presentation/media_viewer_screen.dart';
import '../application/analysis_service.dart';
import 'observation_overlay.dart';
import 'observation_tile.dart';

/// Runs the on-device analyzer on one photo, lets the user keep relevant
/// hypotheses, and add manual observations by drawing a box.
class ImageAnalysisScreen extends ConsumerStatefulWidget {
  const ImageAnalysisScreen({super.key, required this.siteId, required this.imageId});

  final String siteId;
  final String imageId;

  @override
  ConsumerState<ImageAnalysisScreen> createState() => _ImageAnalysisScreenState();
}

class _ImageAnalysisScreenState extends ConsumerState<ImageAnalysisScreen> {
  AnalysisOutcome? _outcome;
  final Set<int> _selected = {};
  bool _running = false;
  bool _saving = false;
  bool _drawing = false;
  Offset? _dragStart;
  Rect? _draft;
  Size _area = Size.zero;

  Future<void> _run(ScanImage image) async {
    setState(() {
      _running = true;
      _outcome = null;
    });
    final bytes = await ref.read(mediaBytesProvider(image.storagePath).future);
    final outcome = await ref.read(analysisServiceProvider).analyze(bytes);
    if (!mounted) return;
    setState(() {
      _running = false;
      _outcome = outcome;
      _selected
        ..clear()
        ..addAll(List.generate(outcome.detections.length, (i) => i));
    });
  }

  Future<void> _save(ScanImage image) async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final chosen = [for (final i in _selected.toList()..sort()) _outcome!.detections[i]];
    setState(() => _saving = true);
    try {
      await ref.read(analysisServiceProvider).saveDetections(image, chosen);
      messenger.showSnackBar(SnackBar(content: Text(l10n.hypothesesSaved)));
      if (mounted) setState(() => _outcome = null);
    } catch (e) {
      messenger.showSnackBar(SnackBar(backgroundColor: AppColors.red, content: Text(errorMessage(l10n, e))));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _finishDraft(ScanImage image) async {
    final r = _draft;
    setState(() {
      _draft = null;
      _dragStart = null;
    });
    if (r == null || r.width < 8 || r.height < 8 || _area.isEmpty) return;
    final box = NormRect(
      (r.left / _area.width).clamp(0.0, 1.0),
      (r.top / _area.height).clamp(0.0, 1.0),
      (r.width / _area.width).clamp(0.001, 1.0),
      (r.height / _area.height).clamp(0.001, 1.0),
    );
    final result = await showDialog<(VisualIndicator, String)>(
      context: context,
      builder: (_) => const _ManualObservationDialog(),
    );
    if (result == null || !mounted) return;
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(analysisServiceProvider).addManual(image, indicator: result.$1, box: box, comment: result.$2);
      messenger.showSnackBar(SnackBar(content: Text(l10n.observationSaved)));
      if (mounted) setState(() => _drawing = false);
    } catch (e) {
      messenger.showSnackBar(SnackBar(backgroundColor: AppColors.red, content: Text(errorMessage(l10n, e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final record = ref.watch(imageRecordProvider((siteId: widget.siteId, imageId: widget.imageId)));
    final image = record.value;
    final service = ref.watch(analysisServiceProvider);
    final info = service.analyzer.info;
    final saved = ref.watch(imageObservationsProvider((siteId: widget.siteId, imageId: widget.imageId))).value ??
        const <AiObservation>[];
    final analyzed = AnalysisService.alreadyAnalyzed(saved, info);
    final outcome = _outcome;

    if (image == null) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.aiAnalysisTitle)),
        body: Center(child: record.isLoading ? const CircularProgressIndicator() : Text(l10n.noMedia)),
      );
    }

    final boxes = [
      for (final o in saved)
        OverlayBox(o.box, o.indicator, label: o.indicator.label(l10n), dimmed: o.reviewStatus == ReviewStatus.dismissed),
      if (outcome != null)
        for (final (i, d) in outcome.detections.indexed)
          if (_selected.contains(i))
            OverlayBox(d.box, d.indicator, label: '${d.indicator.label(l10n)} ${(d.score * 100).round()} %', dashed: true),
    ];

    return Scaffold(
      appBar: AppBar(title: Text(l10n.aiAnalysisTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          NoticeBanner(kind: NoticeKind.info, message: l10n.aiDisclaimer),
          const SizedBox(height: 6),
          Text(l10n.analyzerHeuristic(info.id, info.version),
              key: const Key('analysis.analyzerInfo'), style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: ColoredBox(
              color: Colors.black,
              child: Center(
                child: ref.watch(imageSizeProvider(image.storagePath)).when(
                      loading: () => const Padding(padding: EdgeInsets.all(40), child: CircularProgressIndicator()),
                      error: (e, _) => Text(errorMessage(l10n, e)),
                      data: (size) => AspectRatio(
                        aspectRatio: size.width / size.height,
                        child: LayoutBuilder(builder: (context, c) {
                          _area = Size(c.maxWidth, c.maxHeight);
                          return GestureDetector(
                            key: const Key('analysis.canvas'),
                            onPanStart: _drawing ? (d) => setState(() => _dragStart = d.localPosition) : null,
                            onPanUpdate: _drawing
                                ? (d) => setState(() => _draft = Rect.fromPoints(_dragStart!, d.localPosition))
                                : null,
                            onPanEnd: _drawing ? (_) => _finishDraft(image) : null,
                            child: Stack(fit: StackFit.expand, children: [
                              AnnotatedPhoto(image: image, showAnnotations: false),
                              CustomPaint(
                                painter: ObservationOverlayPainter(boxes,
                                    draft: _draft, textDirection: Directionality.of(context)),
                              ),
                            ]),
                          );
                        }),
                      ),
                    ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (_drawing)
            NoticeBanner(kind: NoticeKind.info, message: l10n.drawBoxHint)
          else
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    key: const Key('analysis.run'),
                    onPressed: _running || analyzed || image.isVideo ? null : () => _run(image),
                    icon: _running
                        ? const SizedBox.square(
                            dimension: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Icon(Icons.auto_awesome_outlined),
                    label: Text(_running ? l10n.analyzing : l10n.runAnalysis),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    key: const Key('analysis.manual'),
                    onPressed: () => setState(() => _drawing = true),
                    icon: const Icon(Icons.highlight_alt),
                    label: Text(l10n.addManualObservation, maxLines: 2),
                  ),
                ),
              ],
            ),
          if (analyzed) ...[
            const SizedBox(height: 8),
            Text(l10n.alreadyAnalyzed(info.id, info.version), style: Theme.of(context).textTheme.bodySmall),
          ],
          if (outcome != null) ...[
            const SizedBox(height: 18),
            Text(l10n.candidates, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            if (outcome.error != null)
              NoticeBanner(
                kind: NoticeKind.info,
                message: outcome.error == AnalysisError.unsupportedFormat ? l10n.analysisUnsupported : l10n.analysisTooSmall,
              )
            else if (outcome.detections.isEmpty)
              NoticeBanner(key: const Key('analysis.none'), kind: NoticeKind.info, message: l10n.noDetection)
            else ...[
              for (final (i, d) in outcome.detections.indexed)
                CheckboxListTile(
                  key: Key('analysis.candidate.$i'),
                  value: _selected.contains(i),
                  onChanged: (v) => setState(() => v! ? _selected.add(i) : _selected.remove(i)),
                  secondary: Icon(d.indicator.icon, color: d.indicator.color),
                  title: Text('${d.indicator.label(l10n)} · ${l10n.scoreLabel((d.score * 100).round())}'),
                  subtitle: Text(d.indicator.description(l10n, d.details)),
                ),
              const SizedBox(height: 8),
              FilledButton(
                key: const Key('analysis.save'),
                onPressed: _saving || _selected.isEmpty ? null : () => _save(image),
                child: Text(l10n.saveHypotheses(_selected.length)),
              ),
            ],
          ],
          if (saved.isNotEmpty) ...[
            const SizedBox(height: 22),
            Text(l10n.savedObservations, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            for (final o in saved)
              Padding(padding: const EdgeInsets.only(bottom: 10), child: ObservationTile(observation: o)),
          ],
        ],
      ),
    );
  }
}

class _ManualObservationDialog extends StatefulWidget {
  const _ManualObservationDialog();

  @override
  State<_ManualObservationDialog> createState() => _ManualObservationDialogState();
}

class _ManualObservationDialogState extends State<_ManualObservationDialog> {
  VisualIndicator _indicator = VisualIndicator.inspectionCover;
  final _comment = TextEditingController();

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      title: Text(l10n.manualObservation),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          DropdownButtonFormField<VisualIndicator>(
            key: const Key('manual.indicator'),
            initialValue: _indicator,
            isExpanded: true,
            decoration: InputDecoration(labelText: l10n.indicatorLabel),
            items: [
              for (final v in VisualIndicator.values)
                DropdownMenuItem(value: v, child: Text(v.label(l10n), overflow: TextOverflow.ellipsis)),
            ],
            onChanged: (v) => setState(() => _indicator = v!),
          ),
          const SizedBox(height: 12),
          TextField(controller: _comment, decoration: InputDecoration(labelText: l10n.commentLabel), maxLines: 2),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.cancel)),
        FilledButton(
          key: const Key('manual.save'),
          style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
          onPressed: () => Navigator.pop(context, (_indicator, _comment.text)),
          child: Text(l10n.save),
        ),
      ],
    );
  }
}
