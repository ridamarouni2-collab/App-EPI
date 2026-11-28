import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/backend/repository_providers.dart';
import '../../../core/utils/l10n_extensions.dart';
import '../../../models/annotation.dart';
import '../../../models/scan_image.dart';
import '../application/scan_providers.dart';
import 'annotation_painter.dart';
import 'media_viewer_screen.dart';

const annotationColors = <Color>[
  AppColors.orange,
  AppColors.red,
  AppColors.green,
  AppColors.documentedBlue,
  Colors.white,
];

class AnnotationEditorScreen extends ConsumerWidget {
  const AnnotationEditorScreen({super.key, required this.siteId, required this.imageId});

  final String siteId;
  final String imageId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final record = ref.watch(imageRecordProvider((siteId: siteId, imageId: imageId)));
    return switch (record) {
      AsyncData(value: final img?) when !img.isVideo => _Editor(image: img),
      AsyncData() => Scaffold(appBar: AppBar(), body: Center(child: Text(context.l10n.noMedia))),
      AsyncError(:final error) =>
        Scaffold(appBar: AppBar(), body: Center(child: Text(errorMessage(context.l10n, error)))),
      _ => const Scaffold(body: Center(child: CircularProgressIndicator())),
    };
  }
}

class _Editor extends ConsumerStatefulWidget {
  const _Editor({required this.image});
  final ScanImage image;

  @override
  ConsumerState<_Editor> createState() => _EditorState();
}

class _EditorState extends ConsumerState<_Editor> {
  late List<Annotation> _items = [...widget.image.annotations];
  AnnotationKind _tool = AnnotationKind.freehand;
  Color _color = annotationColors.first;
  List<NormPoint> _draft = [];
  bool _saving = false;

  bool get _dirty => !_sameAs(widget.image.annotations);

  bool _sameAs(List<Annotation> other) =>
      other.length == _items.length &&
      [for (var i = 0; i < other.length; i++) identical(other[i], _items[i])].every((e) => e);

  NormPoint _norm(Offset p, Size size) =>
      NormPoint((p.dx / size.width).clamp(0.0, 1.0), (p.dy / size.height).clamp(0.0, 1.0));

  Annotation? _draftAnnotation() {
    if (_draft.isEmpty) return null;
    return switch (_tool) {
      AnnotationKind.freehand =>
        Annotation(kind: _tool, points: _draft, color: _color.toARGB32()),
      AnnotationKind.arrow || AnnotationKind.circle => _draft.length < 2
          ? null
          : Annotation(kind: _tool, points: [_draft.first, _draft.last], color: _color.toARGB32()),
      AnnotationKind.label => null,
    };
  }

  void _commitDraft() {
    final a = _draftAnnotation();
    setState(() {
      _draft = [];
      if (a == null || _items.length >= Annotation.maxPerImage) return;
      // Ignore accidental taps for shapes.
      if (a.kind != AnnotationKind.freehand) {
        final dx = a.points[1].x - a.points[0].x;
        final dy = a.points[1].y - a.points[0].y;
        if (dx * dx + dy * dy < 0.0004) return;
      }
      _items = [
        ..._items,
        a.kind == AnnotationKind.freehand
            ? Annotation(kind: a.kind, points: Annotation.simplify(a.points), color: a.color)
            : a,
      ];
    });
  }

  Future<void> _addLabel(NormPoint at) async {
    final l10n = context.l10n;
    final controller = TextEditingController();
    final text = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.labelText),
        content: TextField(
          key: const Key('annotation.labelText'),
          controller: controller,
          autofocus: true,
          maxLength: Annotation.maxTextLength,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(l10n.cancel)),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: Text(l10n.ok),
          ),
        ],
      ),
    );
    controller.dispose();
    if (text == null || text.isEmpty || _items.length >= Annotation.maxPerImage) return;
    setState(() => _items = [
          ..._items,
          Annotation(kind: AnnotationKind.label, points: [at], color: _color.toARGB32(), text: text),
        ]);
  }

  Future<void> _save() async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _saving = true);
    try {
      await ref.read(scanImagesRepositoryProvider).update(widget.image.copyWith(annotations: _items));
      messenger.showSnackBar(SnackBar(content: Text(l10n.annotationsSaved)));
      if (mounted) context.pop();
    } catch (e) {
      messenger.showSnackBar(SnackBar(backgroundColor: AppColors.red, content: Text(errorMessage(l10n, e))));
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<bool> _confirmDiscard() async {
    final l10n = context.l10n;
    return await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            content: Text(l10n.discardChangesQuestion),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l10n.cancel)),
              TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(l10n.discard)),
            ],
          ),
        ) ??
        false;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final bytes = ref.watch(mediaBytesProvider(widget.image.storagePath)).value;
    final size = ref.watch(imageSizeProvider(widget.image.storagePath)).value;
    final draft = _draftAnnotation();
    final shown = [..._items, ?draft];

    return PopScope(
      canPop: !_dirty || _saving,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _confirmDiscard() && context.mounted) {
          setState(() => _items = [...widget.image.annotations]);
          context.pop();
        }
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          title: Text(l10n.annotationTitle),
          actions: [
            IconButton(
              tooltip: l10n.undo,
              onPressed: _items.isEmpty ? null : () => setState(() => _items = _items.sublist(0, _items.length - 1)),
              icon: const Icon(Icons.undo),
            ),
            IconButton(
              tooltip: l10n.clearAll,
              onPressed: _items.isEmpty ? null : () => setState(() => _items = []),
              icon: const Icon(Icons.delete_sweep_outlined),
            ),
            TextButton(
              key: const Key('annotation.save'),
              onPressed: _saving || !_dirty ? null : _save,
              child: Text(l10n.save,
                  style: TextStyle(color: _dirty ? AppColors.green : Colors.white38, fontWeight: FontWeight.w700)),
            ),
          ],
        ),
        body: Column(
          children: [
            Container(
              width: double.infinity,
              color: AppColors.navy,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Text(l10n.annotationNotice, style: const TextStyle(color: Colors.white70, fontSize: 12)),
            ),
            Expanded(
              child: Center(
                child: bytes == null || size == null
                    ? const CircularProgressIndicator()
                    : AspectRatio(
                        aspectRatio: size.width / size.height,
                        child: LayoutBuilder(
                          builder: (context, box) {
                            final area = Size(box.maxWidth, box.maxHeight);
                            return GestureDetector(
                              key: const Key('annotation.canvas'),
                              onPanStart: _tool == AnnotationKind.label
                                  ? null
                                  : (d) => setState(() => _draft = [_norm(d.localPosition, area)]),
                              onPanUpdate: _tool == AnnotationKind.label
                                  ? null
                                  : (d) => setState(() => _draft = [..._draft, _norm(d.localPosition, area)]),
                              onPanEnd: _tool == AnnotationKind.label ? null : (_) => _commitDraft(),
                              onTapUp: _tool == AnnotationKind.label
                                  ? (d) => _addLabel(_norm(d.localPosition, area))
                                  : null,
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  Image.memory(bytes, fit: BoxFit.fill, gaplessPlayback: true),
                                  CustomPaint(
                                    painter: AnnotationPainter(shown, textDirection: Directionality.of(context)),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    SegmentedButton<AnnotationKind>(
                      style: SegmentedButton.styleFrom(
                        foregroundColor: Colors.white,
                        selectedForegroundColor: Colors.white,
                        selectedBackgroundColor: AppColors.navyLight,
                      ),
                      segments: [
                        ButtonSegment(value: AnnotationKind.freehand, icon: const Icon(Icons.gesture), tooltip: l10n.toolFreehand),
                        ButtonSegment(value: AnnotationKind.arrow, icon: const Icon(Icons.north_east), tooltip: l10n.toolArrow),
                        ButtonSegment(value: AnnotationKind.circle, icon: const Icon(Icons.circle_outlined), tooltip: l10n.toolCircle),
                        ButtonSegment(value: AnnotationKind.label, icon: const Icon(Icons.title), tooltip: l10n.toolLabel),
                      ],
                      selected: {_tool},
                      showSelectedIcon: false,
                      onSelectionChanged: (s) => setState(() => _tool = s.first),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (final c in annotationColors)
                          Semantics(
                            button: true,
                            selected: c == _color,
                            label: l10n.color,
                            child: GestureDetector(
                              onTap: () => setState(() => _color = c),
                              child: Container(
                                margin: const EdgeInsets.symmetric(horizontal: 6),
                                width: 32,
                                height: 32,
                                decoration: BoxDecoration(
                                  color: c,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: c == _color ? Colors.white : Colors.white24, width: c == _color ? 3 : 1),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
