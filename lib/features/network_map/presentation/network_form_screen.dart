import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/utils/l10n_extensions.dart';
import '../../../core/utils/permissions.dart';
import '../../../core/widgets/notice_banner.dart';
import '../../../models/geo.dart';
import '../../../models/pipe_enums.dart';
import '../../../models/pipe_network.dart';
import '../../../models/record_meta.dart';
import '../../../models/scan_image.dart';
import '../../../models/verification_status.dart';
import '../../authentication/application/auth_providers.dart';
import '../../scanner/application/scan_providers.dart';
import '../../scanner/presentation/session_detail_screen.dart' show MediaThumbnail;
import '../application/network_service.dart';
import 'evidence_fields.dart';

/// Create or edit a pipe network's attributes. Returns the saved network.
class NetworkFormScreen extends ConsumerStatefulWidget {
  const NetworkFormScreen({super.key, required this.siteId, this.networkId, this.system = CoordinateSystem.localSite});

  final String siteId;
  final String? networkId;
  final CoordinateSystem system;

  @override
  ConsumerState<NetworkFormScreen> createState() => _NetworkFormScreenState();
}

class _NetworkFormScreenState extends ConsumerState<NetworkFormScreen> {
  final _form = GlobalKey<FormState>();
  final _pipeId = TextEditingController();
  final _diameter = TextEditingController();
  final _depth = TextEditingController();
  final _depthRef = TextEditingController();
  final _start = TextEditingController();
  final _end = TextEditingController();
  final _comments = TextEditingController();
  PipeMaterial _material = PipeMaterial.unknown;
  SourceType _source = SourceType.visualObservation;
  VerificationStatus _status = VerificationStatus.suspected;
  List<String> _images = [];
  PipeNetwork? _existing;
  bool _loaded = false;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_pipeId, _diameter, _depth, _depthRef, _start, _end, _comments]) {
      c.dispose();
    }
    super.dispose();
  }

  void _load(List<PipeNetwork> all) {
    if (_loaded) return;
    _loaded = true;
    final n = all.where((x) => x.meta.id == widget.networkId).firstOrNull;
    if (n == null) return;
    _existing = n;
    _pipeId.text = n.pipeId;
    _diameter.text = n.diameterMm == null ? '' : _fmt(n.diameterMm!);
    _depth.text = n.knownDepthMeters == null ? '' : _fmt(n.knownDepthMeters!);
    _depthRef.text = n.depthReference ?? '';
    _start.text = n.startLabel ?? '';
    _end.text = n.endLabel ?? '';
    _comments.text = n.comments ?? '';
    _material = n.material;
    _source = n.sourceType;
    _status = n.verificationStatus;
    _images = [...n.attachedImages];
  }

  static String _fmt(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toString();

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final l10n = context.l10n;
    final choices = EvidenceFields.allowedStatuses(_source, Permissions.statusChoices(ref.read(currentUserProvider)));
    final status = choices.contains(_status) ? _status : choices.first;
    String? opt(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();
    final depth = _source.canProvideDepth ? parseDepth(_depth.text) : null;
    final e = _existing;
    final network = PipeNetwork(
      meta: e?.meta ?? RecordMeta.draft(widget.siteId),
      pipeId: _pipeId.text.trim(),
      material: _material,
      diameterMm: parseDepth(_diameter.text),
      coordinateSystem: e?.coordinateSystem ?? widget.system,
      routeCoordinates: e?.routeCoordinates ?? const [],
      knownDepthMeters: depth,
      depthReference: depth == null ? null : opt(_depthRef),
      sourceType: _source,
      verificationStatus: status,
      comments: opt(_comments),
      attachedImages: _images,
      startLabel: opt(_start),
      endLabel: opt(_end),
    );
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final service = ref.read(networkServiceProvider);
      final saved = e == null ? await service.create(network) : await service.update(network);
      if (mounted) context.pop(saved);
    } catch (err) {
      if (mounted) setState(() => _error = errorMessage(l10n, err));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final user = ref.watch(currentUserProvider);
    if (widget.networkId != null) {
      final all = ref.watch(siteNetworksProvider(widget.siteId));
      if (!all.hasValue) return const Scaffold(body: Center(child: CircularProgressIndicator()));
      _load(all.value!);
    }
    final photos = (ref.watch(siteImagesProvider(widget.siteId)).value ?? const <ScanImage>[])
        .where((i) => !i.isVideo)
        .toList();
    return Scaffold(
      appBar: AppBar(title: Text(widget.networkId == null ? l10n.newNetwork : l10n.editNetwork)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: Form(
            key: _form,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                TextFormField(
                  key: const Key('network.pipeId'),
                  controller: _pipeId,
                  decoration: InputDecoration(labelText: l10n.pipeIdLabel, hintText: 'EF-PEHD-02'),
                  validator: (v) => (v ?? '').trim().isEmpty ? l10n.fieldRequired : null,
                ),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(
                    child: DropdownButtonFormField<PipeMaterial>(
                      key: const Key('network.material'),
                      initialValue: _material,
                      decoration: InputDecoration(labelText: l10n.materialLabel),
                      items: [for (final m in PipeMaterial.values) DropdownMenuItem(value: m, child: Text(m.label(l10n)))],
                      onChanged: (v) => setState(() => _material = v!),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      key: const Key('network.diameter'),
                      controller: _diameter,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(labelText: l10n.diameterLabel, suffixText: 'mm'),
                      validator: (v) {
                        if ((v ?? '').trim().isEmpty) return null;
                        final d = parseDepth(v!);
                        return d == null || d <= 0 || d > 3000 ? l10n.valDiameterOutOfRange : null;
                      },
                    ),
                  ),
                ]),
                const SizedBox(height: 18),
                Text(l10n.evidenceSection, style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 8),
                EvidenceFields(
                  source: _source,
                  status: _status,
                  statusChoices: Permissions.statusChoices(user),
                  depth: _depth,
                  depthReference: _depthRef,
                  onSource: (s) => setState(() => _source = s),
                  onStatus: (s) => setState(() => _status = s),
                ),
                if (!Permissions.canConfirmNetworks(user)) ...[
                  const SizedBox(height: 8),
                  NoticeBanner(kind: NoticeKind.info, message: l10n.inspectorStatusNotice),
                ],
                const SizedBox(height: 18),
                Row(children: [
                  Expanded(
                    child: TextFormField(
                      controller: _start,
                      decoration: InputDecoration(labelText: l10n.startPointLabel, hintText: l10n.startPointHint),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _end,
                      decoration: InputDecoration(labelText: l10n.endPointLabel, hintText: l10n.endPointHint),
                    ),
                  ),
                ]),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _comments,
                  maxLines: 3,
                  decoration: InputDecoration(labelText: l10n.commentLabel),
                ),
                const SizedBox(height: 18),
                Text('${l10n.attachedPhotos} (${_images.length})', style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 8),
                if (photos.isEmpty)
                  Text(l10n.noMedia)
                else
                  SizedBox(
                    height: 96,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        for (final p in photos)
                          Padding(
                            padding: const EdgeInsetsDirectional.only(end: 8),
                            child: SizedBox.square(
                              dimension: 96,
                              child: Stack(fit: StackFit.expand, children: [
                                MediaThumbnail(
                                  key: Key('network.photo.${p.meta.id}'),
                                  image: p,
                                  onTap: () => setState(() => _images.contains(p.meta.id)
                                      ? _images.remove(p.meta.id)
                                      : _images.add(p.meta.id)),
                                ),
                                if (_images.contains(p.meta.id))
                                  const IgnorePointer(
                                    child: ColoredBox(
                                      color: Color(0x6620A66A),
                                      child: Center(child: Icon(Icons.check_circle, color: Colors.white, size: 32)),
                                    ),
                                  ),
                              ]),
                            ),
                          ),
                      ],
                    ),
                  ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  NoticeBanner(kind: NoticeKind.danger, message: _error!),
                ],
                const SizedBox(height: 20),
                FilledButton(
                  key: const Key('network.save'),
                  onPressed: _saving ? null : _save,
                  child: Text(widget.networkId == null ? l10n.createAndDrawRoute : l10n.save),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
