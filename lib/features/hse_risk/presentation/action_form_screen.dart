import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/utils/formatters.dart';
import '../../../core/utils/l10n_extensions.dart';
import '../../../core/widgets/notice_banner.dart';
import '../../authentication/application/auth_providers.dart';
import '../application/hse_service.dart';

class ActionFormScreen extends ConsumerStatefulWidget {
  const ActionFormScreen({super.key, required this.siteId, this.zoneId});
  final String siteId;
  final String? zoneId;

  @override
  ConsumerState<ActionFormScreen> createState() => _ActionFormScreenState();
}

class _ActionFormScreenState extends ConsumerState<ActionFormScreen> {
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _description = TextEditingController();
  final _responsible = TextEditingController();
  DateTime _deadline = DateTime.now().add(const Duration(days: 7));
  bool _assignToMe = false;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _responsible.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final l10n = context.l10n;
    final me = ref.read(currentUserProvider);
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(hseServiceProvider).createAction(
            siteId: widget.siteId,
            title: _title.text,
            description: _description.text,
            responsibleName: _assignToMe ? me!.displayName : _responsible.text,
            responsibleUid: _assignToMe ? me!.id : null,
            deadline: DateTime(_deadline.year, _deadline.month, _deadline.day),
            riskZoneId: widget.zoneId,
          );
      if (mounted) context.pop();
    } catch (e) {
      if (mounted) setState(() => _error = errorMessage(l10n, e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.newAction)),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              key: const Key('action.title'),
              controller: _title,
              decoration: InputDecoration(labelText: l10n.actionTitleLabel, hintText: l10n.actionTitleHint),
              validator: (v) => (v ?? '').trim().isEmpty ? l10n.fieldRequired : null,
            ),
            const SizedBox(height: 12),
            TextFormField(controller: _description, maxLines: 3, decoration: InputDecoration(labelText: l10n.commentLabel)),
            const SizedBox(height: 12),
            CheckboxListTile(
              key: const Key('action.assignToMe'),
              contentPadding: EdgeInsets.zero,
              value: _assignToMe,
              title: Text(l10n.assignToMe),
              onChanged: (v) => setState(() => _assignToMe = v ?? false),
            ),
            if (!_assignToMe)
              TextFormField(
                key: const Key('action.responsible'),
                controller: _responsible,
                decoration: InputDecoration(labelText: l10n.responsibleLabel),
                validator: (v) => !_assignToMe && (v ?? '').trim().isEmpty ? l10n.fieldRequired : null,
              ),
            const SizedBox(height: 12),
            ListTile(
              key: const Key('action.deadline'),
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.event),
              title: Text('${l10n.deadlineLabel} : ${formatDate(context, _deadline)}'),
              onTap: () async {
                final d = await showDatePicker(
                  context: context,
                  initialDate: _deadline,
                  firstDate: DateTime.now().subtract(const Duration(days: 1)),
                  lastDate: DateTime.now().add(const Duration(days: 730)),
                );
                if (d != null) setState(() => _deadline = d);
              },
            ),
            if (_error != null) ...[const SizedBox(height: 8), NoticeBanner(kind: NoticeKind.danger, message: _error!)],
            const SizedBox(height: 16),
            FilledButton(key: const Key('action.save'), onPressed: _saving ? null : _save, child: Text(l10n.save)),
          ],
        ),
      ),
    );
  }
}
