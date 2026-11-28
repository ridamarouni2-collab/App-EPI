import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../app/theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/l10n_extensions.dart';
import '../../../core/widgets/status_chip.dart';
import '../../../models/ai_observation.dart';
import '../../authentication/application/auth_providers.dart';
import '../application/analysis_service.dart';
import 'observation_overlay.dart';

/// One observation with everything the specification asks to display:
/// indicator, score, description, GPS, date/time, recommended action, review.
class ObservationTile extends ConsumerStatefulWidget {
  const ObservationTile({super.key, required this.observation, this.showOpenPhoto = false});

  final AiObservation observation;
  final bool showOpenPhoto;

  @override
  ConsumerState<ObservationTile> createState() => _ObservationTileState();
}

class _ObservationTileState extends ConsumerState<ObservationTile> {
  bool _busy = false;

  Future<void> _review(ReviewStatus status) async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await ref.read(analysisServiceProvider).review(widget.observation, status);
    } catch (e) {
      messenger.showSnackBar(SnackBar(backgroundColor: AppColors.red, content: Text(errorMessage(l10n, e))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final o = widget.observation;
    final user = ref.watch(currentUserProvider);
    final muted = Theme.of(context).textTheme.bodySmall;
    final reviewColor = switch (o.reviewStatus) {
      ReviewStatus.pending => AppColors.orange,
      ReviewStatus.confirmedVisual => AppColors.green,
      ReviewStatus.dismissed => AppColors.rejectedGrey,
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(o.indicator.icon, color: o.indicator.color),
                const SizedBox(width: 8),
                Expanded(child: Text(o.indicator.label(l10n), style: Theme.of(context).textTheme.titleSmall)),
                Pill(label: o.reviewStatus.label(l10n), color: reviewColor),
              ],
            ),
            const SizedBox(height: 6),
            Wrap(spacing: 8, runSpacing: 4, children: [
              o.origin == ObservationOrigin.automatic
                  ? Pill(label: l10n.scoreLabel(((o.confidence ?? 0) * 100).round()), color: AppColors.orange, icon: Icons.auto_awesome_outlined)
                  : Pill(label: l10n.manualObservation, color: AppColors.documentedBlue, icon: Icons.person_outline),
              Pill(label: l10n.statusSuspected, color: AppColors.orange, icon: Icons.help_outline),
            ]),
            const SizedBox(height: 8),
            Text(o.indicator.description(l10n, o.details)),
            if (o.comment != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text('« ${o.comment} »')),
            const SizedBox(height: 6),
            Text('${l10n.analyzedAt} ${formatDateTime(context, o.analyzedAt)}'
                '${o.imageCapturedAt == null ? '' : ' · ${l10n.capturedAt} ${formatDateTime(context, o.imageCapturedAt!)}'}',
                style: muted),
            Text(
              '${l10n.positionLabel} : ${o.position == null ? l10n.notAvailable : formatPosition(o.position!)}',
              style: muted,
            ),
            if (o.origin == ObservationOrigin.automatic)
              Text('${o.method} ${o.methodVersion}', style: muted, textDirection: TextDirection.ltr),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.documentedBlue.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text.rich(TextSpan(children: [
                TextSpan(text: '${l10n.recommendedAction} : ', style: const TextStyle(fontWeight: FontWeight.w700)),
                TextSpan(text: o.indicator.recommendedAction(l10n)),
              ])),
            ),
            if (o.reviewStatus == ReviewStatus.pending && AnalysisService.canReview(user)) ...[
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                  child: OutlinedButton.icon(
                    key: Key('obs.confirm.${o.meta.id}'),
                    onPressed: _busy ? null : () => _review(ReviewStatus.confirmedVisual),
                    icon: const Icon(Icons.visibility_outlined),
                    label: Text(l10n.confirmVisual),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    key: Key('obs.dismiss.${o.meta.id}'),
                    onPressed: _busy ? null : () => _review(ReviewStatus.dismissed),
                    icon: const Icon(Icons.block),
                    label: Text(l10n.dismiss),
                  ),
                ),
              ]),
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(l10n.confirmVisualNote, style: muted),
              ),
            ],
            if (widget.showOpenPhoto)
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton.icon(
                  key: Key('obs.open.${o.meta.id}'),
                  onPressed: () => context.push(AppRoutes.analysis(o.meta.siteId, o.sessionId, o.imageId)),
                  icon: const Icon(Icons.image_search),
                  label: Text(l10n.openPhoto),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
