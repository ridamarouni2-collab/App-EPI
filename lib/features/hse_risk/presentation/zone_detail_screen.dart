import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../app/theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/l10n_extensions.dart';
import '../../../core/widgets/status_chip.dart';
import '../../../models/corrective_action.dart';
import '../../../models/risk_zone.dart';
import '../../authentication/application/auth_providers.dart';
import '../application/hse_service.dart';
import 'hse_widgets.dart';

class ZoneDetailScreen extends ConsumerStatefulWidget {
  const ZoneDetailScreen({super.key, required this.siteId, required this.zoneId});
  final String siteId;
  final String zoneId;

  @override
  ConsumerState<ZoneDetailScreen> createState() => _ZoneDetailScreenState();
}

class _ZoneDetailScreenState extends ConsumerState<ZoneDetailScreen> {
  final _comment = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() f) async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await f();
    } catch (e) {
      messenger.showSnackBar(SnackBar(backgroundColor: AppColors.red, content: Text(errorMessage(l10n, e))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final user = ref.watch(currentUserProvider);
    final zone = (ref.watch(siteZonesProvider(widget.siteId)).value ?? const <RiskZone>[])
        .where((z) => z.meta.id == widget.zoneId)
        .firstOrNull;
    if (zone == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final actions = (ref.watch(siteActionsProvider(widget.siteId)).value ?? const <CorrectiveAction>[])
        .where((a) => a.riskZoneId == zone.meta.id)
        .toList()
      ..sort((a, b) => a.deadline.compareTo(b.deadline));
    final manage = HseService.canManage(user);
    final service = ref.read(hseServiceProvider);
    final muted = Theme.of(context).textTheme.bodySmall;

    return Scaffold(
      appBar: AppBar(title: Text(zone.code)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (zone.isOpen && zone.drillingProhibited) ...[const DrillingWarning(), const SizedBox(height: 12)],
          Text(zone.name, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 6, children: [
            Pill(label: zone.riskLevel.label(l10n), color: zone.riskLevel.color),
            Pill(label: zone.zoneType.label(l10n), color: AppColors.red),
            Pill(label: zone.isOpen ? l10n.zoneOpen : l10n.zoneClosed, color: zone.isOpen ? AppColors.orange : AppColors.rejectedGrey),
          ]),
          const SizedBox(height: 8),
          Text(
            zone.geometry == ZoneGeometry.corridor
                ? l10n.corridorDescription(zone.bufferMeters?.toStringAsFixed(1) ?? '?')
                : l10n.polygonDescription(zone.polygon.length),
            style: muted,
          ),
          if (zone.comments != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(zone.comments!)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, children: [
            TextButton.icon(
              onPressed: () => context.push(AppRoutes.map),
              icon: const Icon(Icons.map_outlined),
              label: Text(l10n.networkMapTitle),
            ),
            if (manage)
              TextButton.icon(
                key: const Key('zone.toggle'),
                onPressed: _busy
                    ? null
                    : () => _run(() => service.setZoneStatus(zone, zone.isOpen ? RiskZoneStatus.closed : RiskZoneStatus.open)),
                icon: Icon(zone.isOpen ? Icons.lock_outline : Icons.lock_open),
                label: Text(zone.isOpen ? l10n.closeZone : l10n.reopenZone),
              ),
          ]),
          const Divider(height: 28),
          Row(children: [
            Expanded(child: Text(l10n.correctiveActionsTitle, style: Theme.of(context).textTheme.titleMedium)),
            if (manage)
              TextButton.icon(
                key: const Key('zone.newAction'),
                onPressed: () => context.push(AppRoutes.newAction(widget.siteId, zone.meta.id)),
                icon: const Icon(Icons.add_task),
                label: Text(l10n.newAction),
              ),
          ]),
          if (actions.isEmpty) Text(l10n.noActions, style: muted),
          for (final a in actions) Padding(padding: const EdgeInsets.only(bottom: 8), child: ActionTile(action: a)),
          const Divider(height: 28),
          Text(l10n.inspectionComments, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 6),
          if (zone.journal.isEmpty) Text(l10n.noComments, style: muted),
          for (final c in zone.journal.reversed)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.comment_outlined),
              title: Text(c.text),
              subtitle: Text('${c.byName} — ${formatDateTime(context, c.at)}'),
            ),
          if (manage)
            Row(children: [
              Expanded(
                child: TextField(
                  key: const Key('zone.comment'),
                  controller: _comment,
                  decoration: InputDecoration(hintText: l10n.addInspectionComment, isDense: true),
                ),
              ),
              IconButton(
                key: const Key('zone.comment.send'),
                tooltip: l10n.save,
                onPressed: _busy
                    ? null
                    : () {
                        final t = _comment.text.trim();
                        if (t.isEmpty) return;
                        _run(() async {
                          await service.addComment(zone, t);
                          _comment.clear();
                        });
                      },
                icon: const Icon(Icons.send),
              ),
            ]),
        ],
      ),
    );
  }
}
