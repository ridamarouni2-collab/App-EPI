import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../core/utils/geometry.dart';
import '../../../core/utils/l10n_extensions.dart';
import '../../../core/widgets/status_chip.dart';
import '../../../models/pipe_enums.dart';
import '../../../models/pipe_network.dart';
import '../../../models/verification_status.dart';
import '../../sites/application/site_providers.dart';
import '../application/network_service.dart';

class NetworksListScreen extends ConsumerStatefulWidget {
  const NetworksListScreen({super.key});

  @override
  ConsumerState<NetworksListScreen> createState() => _NetworksListScreenState();
}

class _NetworksListScreenState extends ConsumerState<NetworksListScreen> {
  VerificationStatus? _status;
  PipeMaterial? _material;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final site = ref.watch(currentSiteProvider).value;
    final all = site == null ? const <PipeNetwork>[] : ref.watch(siteNetworksProvider(site.meta.id)).value ?? const <PipeNetwork>[];
    final list = all.where((n) => (_status == null || n.verificationStatus == _status) && (_material == null || n.material == _material)).toList();
    return Scaffold(
      appBar: AppBar(title: Text(l10n.networksListTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Wrap(spacing: 6, runSpacing: 6, children: [
            ChoiceChip(label: Text(l10n.filterAllMasc), selected: _status == null, onSelected: (_) => setState(() => _status = null)),
            for (final s in VerificationStatus.values)
              ChoiceChip(
                key: Key('networks.status.${s.name}'),
                label: Text(s.label(l10n)),
                selected: _status == s,
                onSelected: (_) => setState(() => _status = s),
              ),
          ]),
          const SizedBox(height: 8),
          DropdownButtonFormField<PipeMaterial?>(
            initialValue: _material,
            decoration: InputDecoration(labelText: l10n.materialLabel, isDense: true),
            items: [
              DropdownMenuItem(value: null, child: Text(l10n.allMaterials)),
              for (final m in PipeMaterial.values) DropdownMenuItem(value: m, child: Text(m.label(l10n))),
            ],
            onChanged: (v) => setState(() => _material = v),
          ),
          const SizedBox(height: 12),
          if (list.isEmpty)
            Padding(padding: const EdgeInsets.all(24), child: Center(child: Text(l10n.noNetworks)))
          else
            for (final n in list)
              Card(
                child: ListTile(
                  key: Key('networks.item.${n.meta.id}'),
                  leading: Icon(n.verificationStatus.icon, color: n.verificationStatus.color),
                  title: Text(n.pipeId, textDirection: TextDirection.ltr),
                  subtitle: Text([
                    n.material.label(l10n),
                    if (n.diameterMm != null) 'Ø ${n.diameterMm!.toStringAsFixed(0)} mm',
                    '${routeLengthMeters(n.routeCoordinates, n.coordinateSystem).toStringAsFixed(1)} m',
                    n.sourceType.label(l10n),
                    if (n.knownDepthMeters != null) l10n.depthShort(n.knownDepthMeters!.toStringAsFixed(2)),
                  ].join(' · ')),
                  trailing: Pill(label: n.verificationStatus.label(l10n), color: n.verificationStatus.color),
                  onTap: () => context.push(AppRoutes.mapFor(n.meta.id)),
                ),
              ),
        ],
      ),
    );
  }
}
