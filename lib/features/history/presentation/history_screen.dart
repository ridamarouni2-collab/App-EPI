import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../app/theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/l10n_extensions.dart';
import '../../../models/scan_image.dart';
import '../../../models/scan_session.dart';
import '../../authentication/application/auth_providers.dart';
import '../../scanner/application/scan_providers.dart';
import '../../scanner/presentation/new_session_sheet.dart';
import '../../scanner/presentation/session_detail_screen.dart';
import '../../sites/application/site_providers.dart';

enum StatusFilter { all, open, closed }

enum PeriodFilter { all, days7, days30 }

class HistoryFilter {
  const HistoryFilter({
    this.query = '',
    this.status = StatusFilter.all,
    this.period = PeriodFilter.all,
    this.mineOnly = false,
  });

  final String query;
  final StatusFilter status;
  final PeriodFilter period;
  final bool mineOnly;

  HistoryFilter copyWith({String? query, StatusFilter? status, PeriodFilter? period, bool? mineOnly}) =>
      HistoryFilter(
        query: query ?? this.query,
        status: status ?? this.status,
        period: period ?? this.period,
        mineOnly: mineOnly ?? this.mineOnly,
      );

  bool matches(ScanSession s, {required String? userId, required DateTime now}) {
    if (status == StatusFilter.open && !s.isOpen) return false;
    if (status == StatusFilter.closed && s.isOpen) return false;
    if (mineOnly && s.inspectorId != userId) return false;
    final days = switch (period) {
      PeriodFilter.all => null,
      PeriodFilter.days7 => 7,
      PeriodFilter.days30 => 30,
    };
    if (days != null && s.startedAt.isBefore(now.subtract(Duration(days: days)))) return false;
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    return [s.reference, s.areaDescription, s.notes, s.inspectorName]
        .whereType<String>()
        .any((f) => f.toLowerCase().contains(q));
  }
}

class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  HistoryFilter _filter = const HistoryFilter();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final site = ref.watch(currentSiteProvider);
    final user = ref.watch(currentUserProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.historyTitle),
        actions: [
          IconButton(
            tooltip: l10n.sitesTitle,
            icon: const Icon(Icons.factory_outlined),
            onPressed: () => context.push(AppRoutes.sites),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('history.newSession'),
        onPressed: () => startNewScanSession(context, ref),
        icon: const Icon(Icons.add_a_photo_outlined),
        label: Text(l10n.newScanSession),
      ),
      body: site.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text(errorMessage(l10n, e))),
        data: (s) {
          if (s == null) {
            return Center(
              child: TextButton.icon(
                onPressed: () => context.push(AppRoutes.sites),
                icon: const Icon(Icons.factory_outlined),
                label: Text(l10n.selectSite),
              ),
            );
          }
          final sessions = ref.watch(siteSessionsProvider(s.meta.id));
          final images = ref.watch(siteImagesProvider(s.meta.id)).value ?? const <ScanImage>[];
          final counts = <String, int>{};
          for (final i in images) {
            counts[i.sessionId] = (counts[i.sessionId] ?? 0) + 1;
          }
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('${l10n.activeSite} : ${s.name}', style: Theme.of(context).textTheme.bodySmall),
                    const SizedBox(height: 8),
                    TextField(
                      key: const Key('history.search'),
                      decoration: InputDecoration(
                        prefixIcon: const Icon(Icons.search),
                        hintText: l10n.searchHint,
                        isDense: true,
                      ),
                      onChanged: (v) => setState(() => _filter = _filter.copyWith(query: v)),
                    ),
                    const SizedBox(height: 8),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final (f, label) in [
                            (StatusFilter.all, l10n.filterAll),
                            (StatusFilter.open, l10n.filterOpen),
                            (StatusFilter.closed, l10n.filterClosed),
                          ])
                            Padding(
                              padding: const EdgeInsetsDirectional.only(end: 6),
                              child: ChoiceChip(
                                key: Key('history.status.${f.name}'),
                                label: Text(label),
                                selected: _filter.status == f,
                                onSelected: (_) => setState(() => _filter = _filter.copyWith(status: f)),
                              ),
                            ),
                          const SizedBox(width: 6),
                          FilterChip(
                            key: const Key('history.mine'),
                            label: Text(l10n.filterMine),
                            selected: _filter.mineOnly,
                            onSelected: (v) => setState(() => _filter = _filter.copyWith(mineOnly: v)),
                          ),
                          const SizedBox(width: 6),
                          DropdownButton<PeriodFilter>(
                            value: _filter.period,
                            underline: const SizedBox.shrink(),
                            items: [
                              DropdownMenuItem(value: PeriodFilter.all, child: Text(l10n.periodAll)),
                              DropdownMenuItem(value: PeriodFilter.days7, child: Text(l10n.period7)),
                              DropdownMenuItem(value: PeriodFilter.days30, child: Text(l10n.period30)),
                            ],
                            onChanged: (p) => setState(() => _filter = _filter.copyWith(period: p)),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: sessions.when(
                  loading: () => const Center(child: CircularProgressIndicator()),
                  error: (e, _) => Center(child: Text(errorMessage(l10n, e))),
                  data: (all) {
                    final now = DateTime.now();
                    final list = all.where((x) => _filter.matches(x, userId: user?.id, now: now)).toList();
                    if (all.isEmpty) {
                      return _EmptyState(title: l10n.noSessions, hint: l10n.noSessionsHint);
                    }
                    if (list.isEmpty) return _EmptyState(title: l10n.noSessions, hint: l10n.noSessionsMatch);
                    return ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                      itemCount: list.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, i) => _SessionCard(
                        session: list[i],
                        mediaCount: counts[list[i].meta.id] ?? 0,
                        onTap: () => context.push(AppRoutes.session(s.meta.id, list[i].meta.id)),
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SessionCard extends StatelessWidget {
  const _SessionCard({required this.session, required this.mediaCount, required this.onTap});

  final ScanSession session;
  final int mediaCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final muted = Theme.of(context).textTheme.bodySmall;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('history.session.${session.meta.id}'),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(session.reference,
                        textDirection: TextDirection.ltr,
                        style: Theme.of(context).textTheme.titleSmall),
                  ),
                  SessionStatusPill(session: session),
                ],
              ),
              const SizedBox(height: 6),
              if (session.areaDescription != null) Text(session.areaDescription!),
              const SizedBox(height: 4),
              Wrap(
                spacing: 14,
                runSpacing: 4,
                children: [
                  _Meta(icon: Icons.schedule, text: formatDateTime(context, session.startedAt), style: muted),
                  _Meta(icon: Icons.badge_outlined, text: session.inspectorName, style: muted),
                  _Meta(icon: Icons.photo_outlined, text: l10n.mediaCount(mediaCount), style: muted),
                  _Meta(
                    icon: session.position == null ? Icons.location_off_outlined : Icons.gps_fixed,
                    text: session.position == null ? l10n.gpsUnavailable : 'GPS',
                    style: muted,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  const _Meta({required this.icon, required this.text, this.style});
  final IconData icon;
  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppColors.rejectedGrey),
          const SizedBox(width: 4),
          Text(text, style: style),
        ],
      );
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.title, required this.hint});
  final String title;
  final String hint;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.history, size: 48, color: AppColors.rejectedGrey),
              const SizedBox(height: 10),
              Text(title, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 4),
              Text(hint, textAlign: TextAlign.center),
            ],
          ),
        ),
      );
}
