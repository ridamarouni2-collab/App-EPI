import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../core/utils/l10n_extensions.dart';
import '../../../core/widgets/notice_banner.dart';
import '../../../models/ai_observation.dart';
import '../../sites/application/site_providers.dart';
import '../application/analysis_service.dart';
import 'observation_tile.dart';

/// All visual hypotheses of the active site, with filters and review.
class AiAnalysisScreen extends ConsumerStatefulWidget {
  const AiAnalysisScreen({super.key});

  @override
  ConsumerState<AiAnalysisScreen> createState() => _AiAnalysisScreenState();
}

class _AiAnalysisScreenState extends ConsumerState<AiAnalysisScreen> {
  VisualIndicator? _indicator;
  ReviewStatus? _review = ReviewStatus.pending;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final site = ref.watch(currentSiteProvider).value;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.aiAnalysisTitle)),
      body: site == null
          ? Center(
              child: TextButton.icon(
                onPressed: () => context.push(AppRoutes.sites),
                icon: const Icon(Icons.factory_outlined),
                label: Text(l10n.selectSite),
              ),
            )
          : ref.watch(siteObservationsProvider(site.meta.id)).when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => Center(child: Text(errorMessage(l10n, e))),
                data: (all) {
                  final list = all
                      .where((o) => (_indicator == null || o.indicator == _indicator) &&
                          (_review == null || o.reviewStatus == _review))
                      .toList();
                  return ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      NoticeBanner(kind: NoticeKind.info, message: l10n.aiDisclaimer),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<VisualIndicator?>(
                        initialValue: _indicator,
                        isExpanded: true,
                        decoration: InputDecoration(labelText: l10n.indicatorLabel, isDense: true),
                        items: [
                          DropdownMenuItem(value: null, child: Text(l10n.allIndicators)),
                          for (final v in VisualIndicator.values)
                            DropdownMenuItem(value: v, child: Text(v.label(l10n), overflow: TextOverflow.ellipsis)),
                        ],
                        onChanged: (v) => setState(() => _indicator = v),
                      ),
                      const SizedBox(height: 8),
                      Wrap(spacing: 6, children: [
                        for (final (v, label) in [
                          (null, l10n.filterAll),
                          (ReviewStatus.pending, l10n.reviewPending),
                          (ReviewStatus.confirmedVisual, l10n.reviewConfirmed),
                          (ReviewStatus.dismissed, l10n.reviewDismissed),
                        ])
                          ChoiceChip(
                            key: Key('ai.review.${v?.name ?? 'all'}'),
                            label: Text(label),
                            selected: _review == v,
                            onSelected: (_) => setState(() => _review = v),
                          ),
                      ]),
                      const SizedBox(height: 12),
                      if (list.isEmpty)
                        Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(children: [
                            Text(l10n.noObservations, style: Theme.of(context).textTheme.titleMedium),
                            const SizedBox(height: 4),
                            Text(l10n.noObservationsHint, textAlign: TextAlign.center),
                          ]),
                        )
                      else
                        for (final o in list)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: ObservationTile(key: Key('obs.${o.meta.id}'), observation: o, showOpenPhoto: true),
                          ),
                    ],
                  );
                },
              ),
    );
  }
}
