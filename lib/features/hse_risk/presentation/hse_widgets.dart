import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../app/theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/l10n_extensions.dart';
import '../../../core/widgets/status_chip.dart';
import '../../../core/widgets/text_fields_dialog.dart';
import '../../../models/corrective_action.dart';
import '../../../models/risk_zone.dart';
import '../../authentication/application/auth_providers.dart';
import '../application/hse_service.dart';

extension RiskLevelColor on RiskLevel {
  Color get color => switch (this) {
        RiskLevel.low => const Color(0xFFE5A50A),
        RiskLevel.medium => AppColors.orange,
        RiskLevel.high => AppColors.red,
        RiskLevel.critical => const Color(0xFF8E1B1B),
      };
}

/// The mandatory drilling warning, shown wherever a zone is displayed.
class DrillingWarning extends StatelessWidget {
  const DrillingWarning({super.key});

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: AppColors.red, borderRadius: BorderRadius.circular(AppTheme.radius)),
        child: Row(children: [
          const Icon(Icons.do_not_disturb_on_outlined, color: Colors.white, size: 30),
          const SizedBox(width: 12),
          Expanded(
            child: Text(context.l10n.hseWarning,
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15)),
          ),
        ]),
      );
}

class ZoneCard extends StatelessWidget {
  const ZoneCard({super.key, required this.zone, required this.openActions});
  final RiskZone zone;
  final int openActions;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final z = zone;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('zone.${z.meta.id}'),
        onTap: () => context.push(AppRoutes.zone(z.meta.siteId, z.meta.id)),
        child: Container(
          decoration: BoxDecoration(border: BorderDirectional(start: BorderSide(color: z.riskLevel.color, width: 6))),
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text('${z.code} · ${z.name}', style: Theme.of(context).textTheme.titleSmall)),
              Pill(label: z.riskLevel.label(l10n), color: z.riskLevel.color),
            ]),
            const SizedBox(height: 6),
            Wrap(spacing: 8, runSpacing: 4, children: [
              Pill(label: z.zoneType.label(l10n), color: AppColors.red, icon: Icons.do_not_disturb_on_outlined),
              Pill(
                label: z.isOpen ? l10n.zoneOpen : l10n.zoneClosed,
                color: z.isOpen ? AppColors.orange : AppColors.rejectedGrey,
              ),
              if (z.geometry == ZoneGeometry.corridor)
                Pill(label: l10n.corridorBuffer(z.bufferMeters?.toStringAsFixed(1) ?? '?'), color: AppColors.documentedBlue),
              if (openActions > 0) Pill(label: l10n.openActionsCount(openActions), color: AppColors.navyLight),
            ]),
          ]),
        ),
      ),
    );
  }
}

/// One corrective action with the transitions the current user may make.
class ActionTile extends ConsumerStatefulWidget {
  const ActionTile({super.key, required this.action, this.zoneLabel});
  final CorrectiveAction action;
  final String? zoneLabel;

  @override
  ConsumerState<ActionTile> createState() => _ActionTileState();
}

class _ActionTileState extends ConsumerState<ActionTile> {
  bool _busy = false;

  Future<void> _set(ActionStatus s) async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    String? comment;
    if (s == ActionStatus.validated) {
      final v = await showTextFieldsDialog(context,
          title: l10n.validateAction, okKey: const Key('action.validate.ok'), fields: [DialogField(l10n.commentLabel)]);
      if (v == null) return;
      comment = v.first;
    }
    setState(() => _busy = true);
    try {
      await ref.read(hseServiceProvider).setActionStatus(widget.action, s, comment: comment);
    } catch (e) {
      messenger.showSnackBar(SnackBar(backgroundColor: AppColors.red, content: Text(errorMessage(l10n, e))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final a = widget.action;
    final user = ref.watch(currentUserProvider);
    final overdue = HseService.isOverdue(a, DateTime.now());
    final manage = HseService.canManage(user);
    final progress = HseService.canProgress(user, a);
    final color = switch (a.status) {
      ActionStatus.validated => AppColors.green,
      ActionStatus.done => AppColors.documentedBlue,
      ActionStatus.cancelled => AppColors.rejectedGrey,
      _ => overdue ? AppColors.red : AppColors.orange,
    };
    Widget btn(String key, String label, ActionStatus s) => TextButton(
          key: Key('action.$key.${a.meta.id}'),
          onPressed: _busy ? null : () => _set(s),
          child: Text(label),
        );
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 8, 6),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(a.title, style: Theme.of(context).textTheme.titleSmall)),
            Pill(label: overdue ? l10n.actionOverdue : a.status.label(l10n), color: color),
          ]),
          if (a.description != null) Text(a.description!),
          const SizedBox(height: 4),
          Text(
            '${l10n.responsibleLabel} : ${a.responsibleName} · ${l10n.deadlineLabel} : ${formatDate(context, a.deadline)}'
            '${widget.zoneLabel == null ? '' : ' · ${widget.zoneLabel}'}',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: overdue ? AppColors.red : null),
          ),
          if (a.status == ActionStatus.validated)
            Text(
              '${l10n.actionValidated}${a.validationComment == null ? '' : ' — « ${a.validationComment} »'}',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.green),
            ),
          Wrap(children: [
            if (progress && a.status == ActionStatus.open) btn('start', l10n.startAction, ActionStatus.inProgress),
            if (progress && (a.status == ActionStatus.open || a.status == ActionStatus.inProgress))
              btn('done', l10n.markDone, ActionStatus.done),
            if (manage && a.status == ActionStatus.done) btn('validate', l10n.validateAction, ActionStatus.validated),
            if (manage && a.status == ActionStatus.done) btn('reopen', l10n.reopen, ActionStatus.inProgress),
            if (manage && a.status != ActionStatus.validated && a.status != ActionStatus.cancelled)
              btn('cancel', l10n.cancelAction, ActionStatus.cancelled),
          ]),
        ]),
      ),
    );
  }
}
