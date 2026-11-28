import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../core/utils/l10n_extensions.dart';
import '../../../core/widgets/notice_banner.dart';
import '../../../models/site.dart';
import '../../dashboard/application/dashboard_providers.dart';
import '../../sites/application/site_providers.dart';
import '../application/scan_session_service.dart';

/// Entry point of the scanner: requires an active site, asks for the area,
/// creates the session and opens the camera.
Future<void> startNewScanSession(BuildContext context, WidgetRef ref) async {
  final site = ref.read(currentSiteProvider).value;
  if (site == null) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(context.l10n.selectSiteFirst)));
    await context.push(AppRoutes.sites);
    return;
  }
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _NewSessionSheet(site: site),
  );
}

class _NewSessionSheet extends ConsumerStatefulWidget {
  const _NewSessionSheet({required this.site});
  final Site site;

  @override
  ConsumerState<_NewSessionSheet> createState() => _NewSessionSheetState();
}

class _NewSessionSheetState extends ConsumerState<_NewSessionSheet> {
  final _area = TextEditingController();
  final _notes = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _area.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    final l10n = context.l10n;
    final router = GoRouter.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final (session, fix) = await ref.read(scanSessionServiceProvider).start(
            siteId: widget.site.meta.id,
            areaDescription: _area.text,
            notes: _notes.text,
          );
      ref.invalidate(dashboardSnapshotProvider);
      if (!mounted) return;
      Navigator.of(context).pop();
      if (fix.failure != null) {
        messenger.showSnackBar(
            SnackBar(content: Text(l10n.sessionStartedNoGps(fix.failure!.message(l10n)))));
      }
      await router.push(AppRoutes.capture(session.meta.siteId, session.meta.id));
    } catch (e) {
      if (mounted) setState(() => _error = errorMessage(l10n, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.newScanSession, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 4),
          Text('${l10n.activeSite} : ${widget.site.name}'),
          const SizedBox(height: 16),
          TextField(
            key: const Key('session.area'),
            controller: _area,
            enabled: !_busy,
            decoration: InputDecoration(labelText: l10n.areaDescription, hintText: l10n.areaDescriptionHint),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _notes,
            enabled: !_busy,
            maxLines: 2,
            decoration: InputDecoration(labelText: l10n.notesLabel),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            NoticeBanner(kind: NoticeKind.danger, message: _error!),
          ],
          const SizedBox(height: 16),
          FilledButton.icon(
            key: const Key('session.start'),
            onPressed: _busy ? null : _start,
            icon: _busy
                ? const SizedBox.square(
                    dimension: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.play_arrow_rounded),
            label: Text(l10n.startSession),
          ),
        ],
      ),
    );
  }
}
