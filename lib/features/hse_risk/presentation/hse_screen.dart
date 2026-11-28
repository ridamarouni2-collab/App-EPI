import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../core/utils/l10n_extensions.dart';
import '../../../models/corrective_action.dart';
import '../../../models/risk_zone.dart';
import '../../authentication/application/auth_providers.dart';
import '../../sites/application/site_providers.dart';
import '../application/hse_service.dart';
import 'hse_widgets.dart';

enum ActionFilter { active, overdue, done, all }

class HseScreen extends ConsumerStatefulWidget {
  const HseScreen({super.key});

  @override
  ConsumerState<HseScreen> createState() => _HseScreenState();
}

class _HseScreenState extends ConsumerState<HseScreen> {
  bool _showClosed = false;
  ActionFilter _actionFilter = ActionFilter.active;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final site = ref.watch(currentSiteProvider).value;
    final user = ref.watch(currentUserProvider);
    if (site == null) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.hseTitle)),
        body: Center(
          child: TextButton.icon(
            onPressed: () => context.push(AppRoutes.sites),
            icon: const Icon(Icons.factory_outlined),
            label: Text(l10n.selectSite),
          ),
        ),
      );
    }
    final zones = ref.watch(siteZonesProvider(site.meta.id)).value ?? const <RiskZone>[];
    final actions = ref.watch(siteActionsProvider(site.meta.id)).value ?? const <CorrectiveAction>[];
    final now = DateTime.now();
    final shownZones = zones.where((z) => _showClosed || z.isOpen).toList()
      ..sort((a, b) => b.riskLevel.index.compareTo(a.riskLevel.index));
    final shownActions = actions.where((a) => switch (_actionFilter) {
          ActionFilter.active => a.status == ActionStatus.open || a.status == ActionStatus.inProgress,
          ActionFilter.overdue => HseService.isOverdue(a, now),
          ActionFilter.done => a.status == ActionStatus.done || a.status == ActionStatus.validated,
          ActionFilter.all => true,
        }).toList()
      ..sort((a, b) => a.deadline.compareTo(b.deadline));
    final zoneCodes = {for (final z in zones) z.meta.id: z.code};
    final overdue = actions.where((a) => HseService.isOverdue(a, now)).length;

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.hseTitle),
          bottom: TabBar(
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: Colors.white,
            tabs: [
              Tab(key: const Key('hse.tab.zones'), text: '${l10n.riskZonesTitle} (${zones.where((z) => z.isOpen).length})'),
              Tab(key: const Key('hse.tab.actions'), text: '${l10n.correctiveActionsTitle}${overdue > 0 ? ' ⚠ $overdue' : ''}'),
            ],
          ),
        ),
        floatingActionButton: HseService.canManage(user)
            ? FloatingActionButton.extended(
                key: const Key('hse.newZone'),
                onPressed: () => context.push(AppRoutes.mapNewZone),
                icon: const Icon(Icons.add_location_alt_outlined),
                label: Text(l10n.newZone),
              )
            : null,
        body: TabBarView(children: [
          ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
            children: [
              const DrillingWarning(),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                key: const Key('hse.drillCheck'),
                onPressed: () => context.push(AppRoutes.drillCheck),
                icon: const Icon(Icons.hardware),
                label: Text(l10n.checkDrillingPoint),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.showClosedZones),
                value: _showClosed,
                onChanged: (v) => setState(() => _showClosed = v),
              ),
              if (shownZones.isEmpty)
                Padding(padding: const EdgeInsets.all(24), child: Center(child: Text(l10n.noZones)))
              else
                for (final z in shownZones)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: ZoneCard(
                      zone: z,
                      openActions: actions
                          .where((a) => a.riskZoneId == z.meta.id &&
                              (a.status == ActionStatus.open || a.status == ActionStatus.inProgress))
                          .length,
                    ),
                  ),
            ],
          ),
          ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Wrap(spacing: 6, children: [
                for (final (f, label) in [
                  (ActionFilter.active, l10n.actionsActive),
                  (ActionFilter.overdue, l10n.actionOverdue),
                  (ActionFilter.done, l10n.actionsCompleted),
                  (ActionFilter.all, l10n.filterAll),
                ])
                  ChoiceChip(
                    key: Key('actions.filter.${f.name}'),
                    label: Text(label),
                    selected: _actionFilter == f,
                    onSelected: (_) => setState(() => _actionFilter = f),
                  ),
              ]),
              const SizedBox(height: 10),
              if (shownActions.isEmpty)
                Padding(padding: const EdgeInsets.all(24), child: Center(child: Text(l10n.noActions)))
              else
                for (final a in shownActions)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: ActionTile(action: a, zoneLabel: zoneCodes[a.riskZoneId]),
                  ),
            ],
          ),
        ]),
      ),
    );
  }
}
