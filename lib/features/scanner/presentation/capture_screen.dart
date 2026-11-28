import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/utils/l10n_extensions.dart';
import '../../../models/scan_image.dart';
import '../../../repositories/media_storage_repository.dart';
import '../application/capture_queue.dart';
import '../application/scan_providers.dart';

/// Cameras of the device; empty when none / unsupported (overridable in tests).
final cameraDescriptionsProvider = FutureProvider<List<CameraDescription>>((ref) async {
  try {
    return await availableCameras();
  } catch (_) {
    return const [];
  }
});

/// Content type from the reported MIME type or the file extension.
String? contentTypeFor(XFile file) {
  final mime = file.mimeType;
  if (mime != null && MediaPolicy.extensionFor(mime) != null) return mime;
  final name = file.name.toLowerCase();
  if (name.endsWith('.jpg') || name.endsWith('.jpeg')) return 'image/jpeg';
  if (name.endsWith('.png')) return 'image/png';
  if (name.endsWith('.heic')) return 'image/heic';
  if (name.endsWith('.mp4')) return 'video/mp4';
  if (name.endsWith('.mov')) return 'video/quicktime';
  if (name.endsWith('.webm')) return 'video/webm';
  return mime;
}

class CaptureScreen extends ConsumerStatefulWidget {
  const CaptureScreen({super.key, required this.siteId, required this.sessionId});

  final String siteId;
  final String sessionId;

  @override
  ConsumerState<CaptureScreen> createState() => _CaptureScreenState();
}

class _CaptureScreenState extends ConsumerState<CaptureScreen> with WidgetsBindingObserver {
  static const maxVideo = Duration(seconds: 60);

  CameraController? _controller;
  String? _cameraError;
  FlashMode _flash = FlashMode.off;
  bool _flashSupported = false;
  bool _recording = false;
  Duration _elapsed = Duration.zero;
  Timer? _timer;

  SessionKey get _key => (siteId: widget.siteId, sessionId: widget.sessionId);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initCamera();
  }

  Future<void> _initCamera() async {
    final cameras = await ref.read(cameraDescriptionsProvider.future);
    if (!mounted) return;
    if (cameras.isEmpty) {
      setState(() => _cameraError = context.l10n.cameraUnavailable);
      return;
    }
    final back = cameras.firstWhere(
      (c) => c.lensDirection == CameraLensDirection.back,
      orElse: () => cameras.first,
    );
    final controller = CameraController(back, ResolutionPreset.high, enableAudio: true);
    try {
      await controller.initialize();
      // Flash / torch are optional hardware: their absence must never
      // prevent capture (no torch on many tablets, front cameras, web).
      var flashSupported = true;
      try {
        await controller.setFlashMode(FlashMode.off);
      } on CameraException {
        flashSupported = false;
      }
      _flash = FlashMode.off;
      _flashSupported = flashSupported;
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _controller = controller;
        _cameraError = null;
      });
    } on CameraException catch (e) {
      await controller.dispose();
      if (!mounted) return;
      final l10n = context.l10n;
      setState(() => _cameraError = e.code.contains('AccessDenied') || e.code.contains('Restricted')
          ? l10n.cameraPermissionDenied
          : l10n.cameraError(e.code));
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final c = _controller;
    if (state == AppLifecycleState.inactive && c != null) {
      _stopTimer();
      _controller = null;
      _recording = false;
      c.dispose();
    } else if (state == AppLifecycleState.resumed && _controller == null && _cameraError == null) {
      _initCamera();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stopTimer();
    _controller?.dispose();
    super.dispose();
  }

  void _stopTimer() {
    _timer?.cancel();
    _timer = null;
  }

  Future<void> _submitFile(XFile file, DateTime at, CaptureSource source) async {
    final bytes = await file.readAsBytes();
    // The file's own signature wins over its (sometimes missing) name.
    final type = MediaPolicy.sniff(bytes) ?? contentTypeFor(file) ?? 'application/octet-stream';
    // Not awaited: the queue uploads in the background while capture goes on.
    unawaited(ref.read(captureQueueProvider(_key).notifier).submit(
          bytes: bytes,
          contentType: type,
          capturedAt: at,
          source: source,
        ));
  }

  Future<void> _takePhoto() async {
    final c = _controller;
    if (c == null || c.value.isTakingPicture || _recording) return;
    final at = DateTime.now();
    try {
      final file = await c.takePicture();
      await _submitFile(file, at, CaptureSource.camera);
    } on CameraException catch (e) {
      _cameraFailure(e.code);
    }
  }

  Future<void> _toggleVideo() async {
    final c = _controller;
    if (c == null) return;
    if (_recording) {
      await _stopVideo();
      return;
    }
    try {
      await c.startVideoRecording();
      final started = DateTime.now();
      setState(() {
        _recording = true;
        _elapsed = Duration.zero;
      });
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        final e = DateTime.now().difference(started);
        if (e >= maxVideo) {
          _stopVideo();
        } else if (mounted) {
          setState(() => _elapsed = e);
        }
      });
      _videoStartedAt = started;
    } on CameraException catch (e) {
      _cameraFailure(e.code);
    }
  }

  DateTime? _videoStartedAt;

  Future<void> _stopVideo() async {
    final c = _controller;
    _stopTimer();
    if (c == null || !c.value.isRecordingVideo) return;
    try {
      final file = await c.stopVideoRecording();
      if (mounted) setState(() => _recording = false);
      await _submitFile(file, _videoStartedAt ?? DateTime.now(), CaptureSource.camera);
    } on CameraException catch (e) {
      if (mounted) setState(() => _recording = false);
      _cameraFailure(e.code);
    }
  }

  Future<void> _cycleFlash() async {
    final c = _controller;
    if (c == null) return;
    const order = [FlashMode.off, FlashMode.auto, FlashMode.always, FlashMode.torch];
    // Try the following modes until one is accepted by the hardware.
    for (var step = 1; step < order.length; step++) {
      final next = order[(order.indexOf(_flash) + step) % order.length];
      try {
        await c.setFlashMode(next);
        if (mounted) setState(() => _flash = next);
        return;
      } on CameraException {
        continue;
      }
    }
    if (mounted) setState(() => _flashSupported = false);
  }

  Future<void> _importFromGallery() async {
    final picked = await ImagePicker().pickMultipleMedia();
    for (final f in picked) {
      // The original capture time is unknown: the import time is recorded
      // and the media is labelled "imported".
      await _submitFile(f, DateTime.now(), CaptureSource.gallery);
    }
  }

  void _cameraFailure(String code) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(context.l10n.cameraError(code))));
  }

  (IconData, String) _flashVisual() {
    final l10n = context.l10n;
    return switch (_flash) {
      FlashMode.off => (Icons.flash_off, l10n.flashOff),
      FlashMode.auto => (Icons.flash_auto, l10n.flashAuto),
      FlashMode.always => (Icons.flash_on, l10n.flashOn),
      FlashMode.torch => (Icons.flashlight_on, l10n.torch),
    };
  }

  Future<void> _finish() async {
    if (_recording) await _stopVideo();
    if (mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final queue = ref.watch(captureQueueProvider(_key));
    final done = queue.where((i) => i.status == CaptureStatus.done).length;
    final c = _controller;
    final (flashIcon, flashLabel) = _flashVisual();

    return PopScope(
      canPop: !_recording,
      child: Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          title: Text(l10n.savedMediaCount(done), key: const Key('capture.count')),
          actions: [
            if (c != null && _flashSupported)
              IconButton(
                key: const Key('capture.flash'),
                tooltip: flashLabel,
                onPressed: _recording ? null : _cycleFlash,
                icon: Icon(flashIcon),
              ),
            TextButton(
              key: const Key('capture.finish'),
              onPressed: _finish,
              child: Text(l10n.finish, style: const TextStyle(color: Colors.white)),
            ),
          ],
        ),
        body: Column(
          children: [
            Container(
              width: double.infinity,
              color: AppColors.navy,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Text(l10n.cameraNotice,
                  style: const TextStyle(color: Colors.white70, fontSize: 12)),
            ),
            Expanded(
              child: Center(
                child: c != null
                    ? CameraPreview(c)
                    : _cameraError != null
                        ? Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(_cameraError!,
                                key: const Key('capture.error'),
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: Colors.white)),
                          )
                        : const CircularProgressIndicator(),
              ),
            ),
            if (_recording)
              Padding(
                padding: const EdgeInsets.all(6),
                child: Text(
                  '● ${_elapsed.inSeconds}s / ${maxVideo.inSeconds}s',
                  style: const TextStyle(color: AppColors.red, fontWeight: FontWeight.w700),
                ),
              ),
            _QueueStrip(items: queue, sessionKey: _key),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconButton.filledTonal(
                      key: const Key('capture.gallery'),
                      tooltip: l10n.importFromGallery,
                      onPressed: _recording ? null : _importFromGallery,
                      icon: const Icon(Icons.photo_library_outlined),
                    ),
                    Semantics(
                      button: true,
                      label: l10n.capturePhoto,
                      child: GestureDetector(
                        onTap: c == null || _recording ? null : _takePhoto,
                        child: Container(
                          width: 76,
                          height: 76,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 4),
                            color: c == null ? Colors.white24 : Colors.white,
                          ),
                        ),
                      ),
                    ),
                    IconButton.filledTonal(
                      key: const Key('capture.video'),
                      tooltip: _recording ? l10n.stopVideo : '${l10n.startVideo} (${l10n.videoLimit(maxVideo.inSeconds)})',
                      onPressed: c == null ? null : _toggleVideo,
                      icon: Icon(_recording ? Icons.stop : Icons.videocam_outlined,
                          color: _recording ? AppColors.red : null),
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

class _QueueStrip extends ConsumerWidget {
  const _QueueStrip({required this.items, required this.sessionKey});

  final List<CaptureItem> items;
  final SessionKey sessionKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (items.isEmpty) return const SizedBox(height: 8);
    final l10n = context.l10n;
    return SizedBox(
      height: 72,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        children: [
          for (final item in items.reversed)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: Tooltip(
                message: switch (item.status) {
                  CaptureStatus.uploading => l10n.uploading,
                  CaptureStatus.done => item.hasPosition
                      ? l10n.savedMediaCount(1)
                      : '${l10n.savedMediaCount(1)} — ${item.locationFailure?.message(l10n) ?? l10n.gpsUnavailable}',
                  CaptureStatus.failed => '${l10n.uploadFailed}: ${mediaErrorMessage(l10n, item.error ?? '')}',
                },
                child: InkWell(
                  onTap: item.status == CaptureStatus.failed && item.error == 'upload_failed'
                      ? () => ref.read(captureQueueProvider(sessionKey).notifier).retry(item.id)
                      : null,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: SizedBox.square(
                          dimension: 60,
                          child: item.isVideo
                              ? const ColoredBox(
                                  color: AppColors.navyLight,
                                  child: Icon(Icons.videocam, color: Colors.white))
                              : Image.memory(item.bytes, fit: BoxFit.cover, cacheWidth: 120,
                                  errorBuilder: (_, _, _) => const ColoredBox(color: AppColors.navyLight)),
                        ),
                      ),
                      switch (item.status) {
                        CaptureStatus.uploading => const SizedBox.square(
                            dimension: 24, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white)),
                        CaptureStatus.done => const Icon(Icons.check_circle, color: AppColors.green),
                        CaptureStatus.failed => const Icon(Icons.refresh, color: AppColors.red),
                      },
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
