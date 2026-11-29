import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../app/theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/l10n_extensions.dart';
import '../../../core/utils/permissions.dart';
import '../../../core/widgets/status_chip.dart';
import '../../../models/scan_image.dart';
import '../../../models/scan_session.dart';
import '../../authentication/application/auth_providers.dart';
import '../../dashboard/application/dashboard_providers.dart';
import '../application/scan_providers.dart';
import '../application/scan_session_service.dart';

class SessionStatusPill extends StatelessWidget {
  const SessionStatusPill({super.key, required this.session});
  final ScanSession session;

  @override
  Widget build(BuildContext context) => session.isOpen
      ? Pill(
          label: context.l10n.sessionOpen,
          color: AppColors.green,
          icon: Icons.fiber_manual_record,
        )
      : Pill(
          label: context.l10n.sessionClosed,
          color: AppColors.rejectedGrey,
          icon: Icons.lock_outline,
        );
}

class SessionDetailScreen extends ConsumerWidget {
  const SessionDetailScreen({
    super.key,
    required this.siteId,
    required this.sessionId,
  });

  final String siteId;
  final String sessionId;

  Future<void> _close(
    BuildContext context,
    WidgetRef ref,
    ScanSession s,
  ) async {
    final l10n = context.l10n;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.closeSession),
        content: Text(l10n.closeSessionConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            key: const Key('session.confirmClose'),
            style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.closeSession),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    try {
      await ref.read(scanSessionServiceProvider).close(s);
      ref.invalidate(dashboardSnapshotProvider);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(errorMessage(l10n, e))));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final key = (siteId: siteId, sessionId: sessionId);
    final session = ref.watch(sessionProvider(key));
    final images = ref.watch(sessionImagesProvider(key));
    final user = ref.watch(currentUserProvider);

    return Scaffold(
      appBar: AppBar(title: Text(session.value?.reference ?? '')),
      body: session.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text(errorMessage(l10n, e))),
        data: (s) {
          if (s == null) return Center(child: Text(l10n.sessionNotFound));
          final canEdit = Permissions.canEditRecord(user, s);
          final media = images.value ?? const <ScanImage>[];
          return LayoutBuilder(
            builder: (context, constraints) {
              final columns = (constraints.maxWidth / 140).floor().clamp(3, 8);
              return CustomScrollView(
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.all(16),
                    sliver: SliverToBoxAdapter(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _SessionInfoCard(session: s),
                          const SizedBox(height: 12),
                          if (s.isOpen && canEdit)
                            Row(
                              children: [
                                Expanded(
                                  child: FilledButton.icon(
                                    key: const Key('session.resume'),
                                    onPressed: () => context.push(
                                      AppRoutes.capture(siteId, sessionId),
                                    ),
                                    icon: const Icon(
                                      Icons.photo_camera_outlined,
                                    ),
                                    label: Text(l10n.resumeCapture),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: OutlinedButton.icon(
                                    key: const Key('session.close'),
                                    onPressed: () => _close(context, ref, s),
                                    icon: const Icon(Icons.lock_outline),
                                    label: Text(l10n.closeSession),
                                  ),
                                ),
                              ],
                            ),
                          const SizedBox(height: 18),
                          Text(
                            '${l10n.mediaTitle} (${media.length})',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 10),
                          if (media.isEmpty && !images.isLoading)
                            Text(l10n.noMedia),
                        ],
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                    sliver: SliverGrid.count(
                      crossAxisCount: columns,
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 8,
                      children: [
                        for (final img in media)
                          MediaThumbnail(
                            key: Key('media.${img.meta.id}'),
                            image: img,
                            onTap: () => context.push(
                              AppRoutes.media(siteId, sessionId, img.meta.id),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

class _SessionInfoCard extends StatelessWidget {
  const _SessionInfoCard({required this.session});
  final ScanSession session;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final s = session;
    final pos = s.position;
    Widget row(
      IconData icon,
      String label,
      String value, {
      bool ltr = false,
    }) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: AppColors.rejectedGrey),
          const SizedBox(width: 8),
          SizedBox(
            width: 110,
            child: Text(label, style: Theme.of(context).textTheme.bodySmall),
          ),
          Expanded(
            child: Text(value, textDirection: ltr ? TextDirection.ltr : null),
          ),
        ],
      ),
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    s.reference,
                    textDirection: TextDirection.ltr,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                SessionStatusPill(session: s),
              ],
            ),
            const SizedBox(height: 8),
            row(
              Icons.badge_outlined,
              l10n.inspector,
              s.inspectorName.isEmpty ? s.inspectorId : s.inspectorName,
            ),
            row(
              Icons.schedule,
              l10n.startedAt,
              formatDateTime(context, s.startedAt),
            ),
            if (s.endedAt != null)
              row(
                Icons.lock_clock,
                l10n.endedAt,
                formatDateTime(context, s.endedAt!),
              ),
            if (s.areaDescription != null)
              row(
                Icons.place_outlined,
                l10n.areaDescription,
                s.areaDescription!,
              ),
            row(
              Icons.gps_fixed,
              l10n.positionLabel,
              pos == null
                  ? l10n.notAvailable
                  : '${formatPosition(pos)}  ${pos.accuracyMeters == null ? '' : l10n.gpsAccuracy(formatAccuracy(pos.accuracyMeters!))}',
              ltr: pos != null,
            ),
            if (s.notes != null) row(Icons.notes, l10n.notesLabel, s.notes!),
          ],
        ),
      ),
    );
  }
}

class MediaThumbnail extends ConsumerWidget {
  const MediaThumbnail({super.key, required this.image, required this.onTap});

  final ScanImage image;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Widget content = image.isVideo
        ? const ColoredBox(
            color: AppColors.navyLight,
            child: Center(
              child: Icon(
                Icons.play_circle_outline,
                color: Colors.white,
                size: 36,
              ),
            ),
          )
        : ref
              .watch(
                mediaBytesProvider(image.thumbnailPath ?? image.storagePath),
              )
              .when(
                data: (b) => Image.memory(
                  b,
                  fit: BoxFit.cover,
                  cacheWidth: 300,
                  gaplessPlayback: true,
                ),
                loading: () => const ColoredBox(color: Color(0x22000000)),
                error: (_, _) => const ColoredBox(
                  color: Color(0x22000000),
                  child: Center(child: Icon(Icons.broken_image_outlined)),
                ),
              );
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: Material(
        child: InkWell(
          onTap: onTap,
          child: Stack(
            fit: StackFit.expand,
            children: [
              content,
              PositionedDirectional(
                top: 4,
                end: 4,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (image.captureSource == CaptureSource.gallery)
                      const _Badge(icon: Icons.photo_library_outlined),
                    if (image.position == null)
                      const _Badge(icon: Icons.location_off_outlined),
                    if (image.annotations.isNotEmpty)
                      const _Badge(icon: Icons.draw_outlined),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.icon});
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsetsDirectional.only(start: 3),
    padding: const EdgeInsets.all(3),
    decoration: BoxDecoration(
      color: Colors.black54,
      borderRadius: BorderRadius.circular(6),
    ),
    child: Icon(icon, size: 14, color: Colors.white),
  );
}
