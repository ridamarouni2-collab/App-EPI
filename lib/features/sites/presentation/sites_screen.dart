import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../app/theme.dart';
import '../../../core/demo/demo_data.dart';
import '../../../core/utils/l10n_extensions.dart';
import '../../../core/utils/permissions.dart';
import '../../../core/widgets/notice_banner.dart';
import '../../../core/widgets/status_chip.dart';
import '../../authentication/application/auth_providers.dart';
import '../application/site_providers.dart';

/// Site list: choose the active site; administrators can create sites.
class SitesScreen extends ConsumerWidget {
  const SitesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final user = ref.watch(currentUserProvider);
    final sites = ref.watch(sitesProvider);
    final current = ref.watch(currentSiteProvider).value;
    final canCreate = Permissions.canCreateSite(user);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.sitesTitle)),
      floatingActionButton: canCreate
          ? FloatingActionButton.extended(
              key: const Key('sites.new'),
              onPressed: () => context.push(AppRoutes.newSite),
              icon: const Icon(Icons.add_business_outlined),
              label: Text(l10n.newSite),
            )
          : null,
      body: sites.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text(errorMessage(l10n, e))),
        data: (list) => list.isEmpty
            ? _Empty(message: canCreate ? l10n.noSitesAdminHint : l10n.noSitesUserHint)
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                children: [
                  for (final s in list)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Card(
                        child: ListTile(
                          key: Key('sites.item.${s.meta.id}'),
                          leading: Icon(
                            s.meta.id == current?.meta.id
                                ? Icons.radio_button_checked
                                : Icons.radio_button_unchecked,
                            color: AppColors.green,
                          ),
                          title: Text(s.name),
                          subtitle: Text([s.companyName, if (s.address != null) s.address!].join(' · ')),
                          trailing: s.meta.id == DemoData.siteId ? DemoBadge(label: l10n.demoBadge) : null,
                          onTap: () async {
                            await ref.read(selectedSiteIdProvider.notifier).select(s.meta.id);
                            if (context.mounted && context.canPop()) context.pop();
                          },
                        ),
                      ),
                    ),
                  if (list.any((s) => s.meta.id == DemoData.siteId))
                    NoticeBanner(kind: NoticeKind.demo, message: l10n.demoSiteNotice),
                ],
              ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.factory_outlined, size: 48, color: AppColors.rejectedGrey),
              const SizedBox(height: 12),
              Text(context.l10n.noSites, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 6),
              Text(message, textAlign: TextAlign.center),
            ],
          ),
        ),
      );
}
