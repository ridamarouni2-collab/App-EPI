import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/backend/repository_providers.dart';
import '../../../core/utils/l10n_extensions.dart';
import '../../../core/widgets/notice_banner.dart';
import '../../../models/app_user.dart';
import '../../../models/user_profile.dart';
import '../../../repositories/user_admin_repository.dart';
import '../../authentication/application/auth_providers.dart';

final _usersProvider = StreamProvider.autoDispose<List<UserProfile>>(
  (ref) => ref.watch(userAdminRepositoryProvider).watchUsers(),
);

/// Administrator screen: assign roles and enable / disable accounts.
/// All changes are executed and audited server-side (Cloud Functions).
class UserManagementScreen extends ConsumerWidget {
  const UserManagementScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final repo = ref.watch(userAdminRepositoryProvider);
    final users = ref.watch(_usersProvider);
    final me = ref.watch(currentUserProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.usersTitle)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (!repo.canManage) ...[
                NoticeBanner(kind: NoticeKind.demo, message: l10n.userAdminDemoNotice),
                const SizedBox(height: 14),
              ],
              ...users.when(
                data: (list) => list.isEmpty
                    ? [Center(child: Text(l10n.noUsers))]
                    : [
                        for (final u in list)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: _UserCard(
                              profile: u,
                              isMe: u.uid == me?.id,
                              enabled: repo.canManage && u.uid != me?.id,
                            ),
                          ),
                      ],
                loading: () => const [Center(child: CircularProgressIndicator())],
                error: (_, _) => [NoticeBanner(kind: NoticeKind.danger, message: l10n.loadError)],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _UserCard extends ConsumerStatefulWidget {
  const _UserCard({required this.profile, required this.isMe, required this.enabled});

  final UserProfile profile;
  final bool isMe;

  /// Administrators cannot change their own role / status (no self-lockout).
  final bool enabled;

  @override
  ConsumerState<_UserCard> createState() => _UserCardState();
}

class _UserCardState extends ConsumerState<_UserCard> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() action, String success) async {
    final messenger = ScaffoldMessenger.of(context);
    final l10n = context.l10n;
    setState(() => _busy = true);
    try {
      await action();
      messenger.showSnackBar(SnackBar(content: Text(success)));
    } on UserAdminException catch (e) {
      messenger.showSnackBar(SnackBar(
        backgroundColor: AppColors.red,
        content: Text(e.code.message(l10n)),
      ));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final p = widget.profile;
    final repo = ref.read(userAdminRepositoryProvider);
    final canEdit = widget.enabled && !_busy;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: p.active ? AppColors.navy : AppColors.rejectedGrey,
                  foregroundColor: Colors.white,
                  child: Text(p.displayName.isEmpty ? '?' : p.displayName[0].toUpperCase()),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(widget.isMe ? '${p.displayName} (${l10n.you})' : p.displayName,
                          style: Theme.of(context).textTheme.titleSmall),
                      Text(p.email,
                          textDirection: TextDirection.ltr,
                          style: Theme.of(context).textTheme.bodySmall),
                    ],
                  ),
                ),
                if (_busy) const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2)),
              ],
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<UserRole?>(
              key: Key('users.role.${p.uid}'),
              initialValue: p.role,
              decoration: InputDecoration(labelText: l10n.roleLabel, isDense: true),
              items: [
                DropdownMenuItem(value: null, child: Text(l10n.roleNone)),
                for (final r in UserRole.values)
                  DropdownMenuItem(value: r, child: Text(r.label(l10n))),
              ],
              onChanged: canEdit
                  ? (r) => _run(() => repo.setRole(p.uid, r), l10n.roleUpdated)
                  : null,
            ),
            SwitchListTile(
              key: Key('users.active.${p.uid}'),
              contentPadding: EdgeInsets.zero,
              title: Text(p.active ? l10n.accountActive : l10n.accountInactive),
              value: p.active,
              onChanged: canEdit
                  ? (v) => _run(() => repo.setActive(p.uid, v), l10n.accountStatusUpdated)
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}
