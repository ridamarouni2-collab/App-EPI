import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/backend/repository_providers.dart';
import '../../../core/services/location_service.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/l10n_extensions.dart';
import '../../../core/widgets/notice_banner.dart';
import '../../../models/geo.dart';
import '../../../models/record_meta.dart';
import '../../../models/site.dart';
import '../application/site_providers.dart';

class SiteFormScreen extends ConsumerStatefulWidget {
  const SiteFormScreen({super.key});

  @override
  ConsumerState<SiteFormScreen> createState() => _SiteFormScreenState();
}

class _SiteFormScreenState extends ConsumerState<SiteFormScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _company = TextEditingController();
  final _address = TextEditingController();
  final _origin = TextEditingController();
  GeoPosition? _position;
  LocationFailure? _gpsFailure;
  bool _locating = false;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_name, _company, _address, _origin]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _locate() async {
    setState(() => _locating = true);
    final fix = await ref.read(locationServiceProvider).currentFix();
    if (!mounted) return;
    setState(() {
      _locating = false;
      _position = fix.position;
      _gpsFailure = fix.failure;
    });
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final l10n = context.l10n;
    setState(() {
      _saving = true;
      _error = null;
    });
    String? opt(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();
    try {
      final site = await ref.read(sitesRepositoryProvider).create(Site(
            meta: const RecordMeta.draft(''),
            name: _name.text.trim(),
            companyName: _company.text.trim(),
            address: opt(_address),
            localOriginDescription: opt(_origin),
            location: _position,
          ));
      await ref.read(selectedSiteIdProvider.notifier).select(site.meta.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.siteCreated)));
      context.pop();
    } catch (e) {
      if (mounted) setState(() => _error = errorMessage(l10n, e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    String? required(String? v) => (v ?? '').trim().isEmpty ? l10n.fieldRequired : null;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.newSite)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Form(
            key: _form,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                TextFormField(
                  key: const Key('site.name'),
                  controller: _name,
                  decoration: InputDecoration(labelText: l10n.siteName),
                  validator: required,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  key: const Key('site.company'),
                  controller: _company,
                  decoration: InputDecoration(labelText: l10n.companyName),
                  validator: required,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _address,
                  decoration: InputDecoration(labelText: l10n.siteAddress),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _origin,
                  maxLines: 2,
                  decoration: InputDecoration(
                    labelText: l10n.siteLocalOrigin,
                    hintText: l10n.siteLocalOriginHint,
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _locating ? null : _locate,
                  icon: _locating
                      ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.my_location),
                  label: Text(l10n.recordGpsPosition),
                ),
                if (_position != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      '${l10n.gpsRecorded(formatAccuracy(_position!.accuracyMeters ?? 0))}\n${formatPosition(_position!)}',
                      style: const TextStyle(color: AppColors.green),
                    ),
                  ),
                if (_gpsFailure != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: NoticeBanner(kind: NoticeKind.info, message: _gpsFailure!.message(l10n)),
                  ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  NoticeBanner(kind: NoticeKind.danger, message: _error!),
                ],
                const SizedBox(height: 20),
                FilledButton(
                  key: const Key('site.save'),
                  onPressed: _saving ? null : _save,
                  child: _saving
                      ? const SizedBox.square(
                          dimension: 22,
                          child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                      : Text(l10n.create),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
