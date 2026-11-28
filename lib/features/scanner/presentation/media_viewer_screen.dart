import 'dart:io' show File;
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../../../app/routes.dart';
import '../../../core/backend/repository_providers.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/l10n_extensions.dart';
import '../../../core/utils/permissions.dart';
import '../../../models/scan_image.dart';
import '../../authentication/application/auth_providers.dart';
import '../application/scan_providers.dart';
import 'annotation_painter.dart';

/// Pixel size of a stored photo (needed to lay out annotations exactly).
final imageSizeProvider = FutureProvider.family<Size, String>((ref, path) async {
  final bytes = await ref.watch(mediaBytesProvider(path).future);
  final codec = await ui.instantiateImageCodec(bytes);
  final frame = await codec.getNextFrame();
  final size = Size(frame.image.width.toDouble(), frame.image.height.toDouble());
  frame.image.dispose();
  return size;
});

final imageRecordProvider = Provider.family<AsyncValue<ScanImage?>, ({String siteId, String imageId})>(
  (ref, k) => ref.watch(siteImagesProvider(k.siteId)).whenData(
        (list) => list.where((i) => i.meta.id == k.imageId).firstOrNull,
      ),
);

/// Photo with its annotation layer, in the image's exact aspect ratio.
class AnnotatedPhoto extends ConsumerWidget {
  const AnnotatedPhoto({super.key, required this.image, required this.showAnnotations});

  final ScanImage image;
  final bool showAnnotations;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bytes = ref.watch(mediaBytesProvider(image.storagePath));
    final size = ref.watch(imageSizeProvider(image.storagePath));
    return switch ((bytes, size)) {
      (AsyncData(value: final b), AsyncData(value: final s)) => AspectRatio(
          aspectRatio: s.width / s.height,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.memory(b, fit: BoxFit.fill, gaplessPlayback: true),
              if (showAnnotations)
                CustomPaint(
                  painter: AnnotationPainter(image.annotations,
                      textDirection: Directionality.of(context)),
                ),
            ],
          ),
        ),
      (AsyncError(:final error), _) || (_, AsyncError(:final error)) =>
        Text(errorMessage(context.l10n, error), style: const TextStyle(color: Colors.white)),
      _ => const CircularProgressIndicator(),
    };
  }
}

class MediaViewerScreen extends ConsumerStatefulWidget {
  const MediaViewerScreen({super.key, required this.siteId, required this.sessionId, required this.imageId});

  final String siteId;
  final String sessionId;
  final String imageId;

  @override
  ConsumerState<MediaViewerScreen> createState() => _MediaViewerScreenState();
}

class _MediaViewerScreenState extends ConsumerState<MediaViewerScreen> {
  bool _showAnnotations = true;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final record = ref.watch(imageRecordProvider((siteId: widget.siteId, imageId: widget.imageId)));
    final user = ref.watch(currentUserProvider);
    final image = record.value;

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        actions: [
          if (image != null && !image.isVideo && image.annotations.isNotEmpty)
            IconButton(
              tooltip: l10n.showAnnotations,
              icon: Icon(_showAnnotations ? Icons.layers : Icons.layers_clear),
              onPressed: () => setState(() => _showAnnotations = !_showAnnotations),
            ),
          if (image != null && !image.isVideo)
            IconButton(
              key: const Key('media.analyze'),
              tooltip: l10n.analyzeImage,
              icon: const Icon(Icons.auto_awesome_outlined),
              onPressed: () => context.push(AppRoutes.analysis(widget.siteId, widget.sessionId, widget.imageId)),
            ),
          if (image != null && !image.isVideo && Permissions.canEditRecord(user, image))
            TextButton.icon(
              key: const Key('media.annotate'),
              onPressed: () => context.push(
                  AppRoutes.annotate(widget.siteId, widget.sessionId, widget.imageId)),
              icon: const Icon(Icons.draw_outlined, color: Colors.white),
              label: Text(l10n.annotate, style: const TextStyle(color: Colors.white)),
            ),
        ],
      ),
      body: record.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text(errorMessage(l10n, e))),
        data: (img) {
          if (img == null) return Center(child: Text(l10n.noMedia));
          return Column(
            children: [
              Expanded(
                child: Center(
                  child: img.isVideo
                      ? _VideoView(image: img)
                      : InteractiveViewer(
                          maxScale: 6,
                          child: AnnotatedPhoto(image: img, showAnnotations: _showAnnotations),
                        ),
                ),
              ),
              _MetadataPanel(image: img),
            ],
          );
        },
      ),
    );
  }
}

class _MetadataPanel extends StatelessWidget {
  const _MetadataPanel({required this.image});
  final ScanImage image;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final pos = image.position;
    final gallery = image.captureSource == CaptureSource.gallery;
    final style = Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.white70);
    Widget line(String label, String value, {bool ltr = false}) => Padding(
          padding: const EdgeInsets.only(bottom: 3),
          child: Text.rich(
            TextSpan(children: [
              TextSpan(text: '$label : ', style: style),
              TextSpan(text: value, style: style?.copyWith(color: Colors.white)),
            ]),
            textDirection: ltr ? TextDirection.ltr : null,
          ),
        );
    return Container(
      width: double.infinity,
      color: const Color(0xFF0B1724),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
      child: SafeArea(
        top: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            line(gallery ? l10n.importedAt : l10n.capturedAt, formatDateTime(context, image.capturedAt)),
            line(l10n.sourceLabel, gallery ? l10n.sourceGallery : l10n.sourceCamera),
            line(
              l10n.positionLabel,
              pos == null
                  ? l10n.notAvailable
                  : '${formatPosition(pos)} ${pos.accuracyMeters == null ? '' : l10n.gpsAccuracy(formatAccuracy(pos.accuracyMeters!))}',
            ),
            line(l10n.sizeLabel, '${formatBytes(image.sizeBytes)} · ${image.contentType}'),
            if (!image.isVideo) line(l10n.annotationTitle, l10n.annotationCount(image.annotations.length)),
            GestureDetector(
              onLongPress: () => Clipboard.setData(ClipboardData(text: image.sha256)),
              child: line(l10n.sha256Label, image.sha256, ltr: true),
            ),
          ],
        ),
      ),
    );
  }
}

class _VideoView extends ConsumerStatefulWidget {
  const _VideoView({required this.image});
  final ScanImage image;

  @override
  ConsumerState<_VideoView> createState() => _VideoViewState();
}

class _VideoViewState extends ConsumerState<_VideoView> {
  VideoPlayerController? _controller;
  bool _unavailable = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final uri = await ref.read(mediaStorageRepositoryProvider).playbackUri(widget.image.storagePath);
    if (!mounted) return;
    if (uri == null) {
      setState(() => _unavailable = true);
      return;
    }
    final c = uri.scheme == 'file'
        ? VideoPlayerController.file(File(uri.toFilePath()))
        : VideoPlayerController.networkUrl(uri);
    try {
      await c.initialize();
    } catch (_) {
      await c.dispose();
      if (mounted) setState(() => _unavailable = true);
      return;
    }
    if (!mounted) {
      await c.dispose();
      return;
    }
    setState(() => _controller = c);
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_unavailable) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Text(context.l10n.videoPlaybackUnavailable,
            textAlign: TextAlign.center, style: const TextStyle(color: Colors.white)),
      );
    }
    final c = _controller;
    if (c == null) return const CircularProgressIndicator();
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(child: AspectRatio(aspectRatio: c.value.aspectRatio, child: VideoPlayer(c))),
        VideoProgressIndicator(c, allowScrubbing: true),
        ValueListenableBuilder(
          valueListenable: c,
          builder: (_, v, _) => IconButton(
            color: Colors.white,
            iconSize: 40,
            icon: Icon(v.isPlaying ? Icons.pause_circle : Icons.play_circle),
            onPressed: () => v.isPlaying ? c.pause() : c.play(),
          ),
        ),
      ],
    );
  }
}
