import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../app/theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/l10n_extensions.dart';
import '../../../core/widgets/notice_banner.dart';
import '../../../models/report.dart';
import '../../../models/site.dart';
import '../../settings/application/settings_controller.dart';
import '../../sites/application/site_providers.dart';
import '../application/report_service.dart';

class ReportsScreen extends ConsumerWidget {
  const ReportsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final site = ref.watch(currentSiteProvider).value;
    if (site == null) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.reportsTitle)),
        body: Center(
          child: TextButton.icon(
            onPressed: () => context.push(AppRoutes.sites),
            icon: const Icon(Icons.factory_outlined),
            label: Text(l10n.selectSite),
          ),
        ),
      );
    }
    final reports =
        ref.watch(siteReportsProvider(site.meta.id)).value ?? const <Report>[];
    return Scaffold(
      appBar: AppBar(title: Text(l10n.reportsTitle)),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('reports.new'),
        onPressed: () => showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          showDragHandle: true,
          builder: (_) => _NewReportSheet(site: site),
        ),
        icon: const Icon(Icons.picture_as_pdf_outlined),
        label: Text(l10n.newReport),
      ),
      body: reports.isEmpty
          ? Center(child: Text(l10n.noReports))
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
              children: [
                for (final r in reports)
                  Card(
                    child: ListTile(
                      key: Key('report.${r.meta.id}'),
                      leading: const Icon(
                        Icons.picture_as_pdf,
                        color: AppColors.red,
                      ),
                      title: Text(
                        r.reference,
                        textDirection: TextDirection.ltr,
                      ),
                      subtitle: Text(
                        '${r.authorName} · ${formatDateTime(context, r.meta.createdAt ?? DateTime.now())}'
                        '${r.periodFrom == null ? '' : '\n${formatDate(context, r.periodFrom!)} – ${formatDate(context, r.periodTo!)}'}'
                        '\n${l10n.reportFingerprint} : ${r.sha256.substring(0, 16)}… · ${formatBytes(r.sizeBytes)}',
                      ),
                      isThreeLine: true,
                      trailing: IconButton(
                        key: Key('report.open.${r.meta.id}'),
                        tooltip: l10n.openReport,
                        icon: const Icon(Icons.ios_share),
                        onPressed: () async {
                          final messenger = ScaffoldMessenger.of(context);
                          try {
                            await ref.read(reportServiceProvider).open(r);
                          } catch (e) {
                            messenger.showSnackBar(
                              SnackBar(content: Text(errorMessage(l10n, e))),
                            );
                          }
                        },
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}

class _NewReportSheet extends ConsumerStatefulWidget {
  const _NewReportSheet({required this.site});
  final Site site;

  @override
  ConsumerState<_NewReportSheet> createState() => _NewReportSheetState();
}

class _NewReportSheetState extends ConsumerState<_NewReportSheet> {
  late DateTimeRange _range = DateTimeRange(
    start: DateTime.now().subtract(const Duration(days: 30)),
    end: DateTime.now(),
  );
  bool _photos = true;
  bool _busy = false;
  String? _error;

  Future<void> _generate() async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final r = await ref
          .read(reportServiceProvider)
          .generate(
            site: widget.site,
            from: DateTime(
              _range.start.year,
              _range.start.month,
              _range.start.day,
            ),
            to: _range.end,
            locale: ref.read(settingsControllerProvider).locale,
            includePhotos: _photos,
          );
      nav.pop();
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.reportReady(r.report.reference))),
      );
      await ref.read(pdfSharerProvider)(r.bytes, '${r.report.reference}.pdf');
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
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.newReport, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 4),
          Text(widget.site.name),
          const SizedBox(height: 12),
          ListTile(
            key: const Key('report.period'),
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.date_range),
            title: Text(
              '${formatDate(context, _range.start)} – ${formatDate(context, _range.end)}',
            ),
            subtitle: Text(l10n.choosePeriod),
            onTap: _busy
                ? null
                : () async {
                    final r = await showDateRangePicker(
                      context: context,
                      firstDate: DateTime(2020),
                      lastDate: DateTime.now(),
                      initialDateRange: _range,
                    );
                    if (r != null) setState(() => _range = r);
                  },
          ),
          Text(
            l10n.reportPeriodHelp,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.reportIncludePhotos),
            subtitle: Text(l10n.reportPhotoLimit(ReportService.maxPhotos)),
            value: _photos,
            onChanged: _busy ? null : (v) => setState(() => _photos = v),
          ),
          if (_error != null)
            NoticeBanner(kind: NoticeKind.danger, message: _error!),
          const SizedBox(height: 12),
          FilledButton.icon(
            key: const Key('report.generate'),
            onPressed: _busy ? null : _generate,
            icon: _busy
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.picture_as_pdf),
            label: Text(_busy ? l10n.generatingReport : l10n.generateReport),
          ),
        ],
      ),
    );
  }
}
