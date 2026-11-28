import 'package:arkit_plugin/arkit_plugin.dart' show ARKitPlugin, ARKitConfiguration;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vector_math/vector_math_64.dart' show Vector3;

import '../../../app/routes.dart';
import '../../../app/theme.dart';
import '../../../core/ar/ar_scene.dart';
import '../../../core/ar/ar_session.dart';
import '../../../core/utils/l10n_extensions.dart';
import '../../../core/utils/permissions.dart';
import '../../../core/widgets/notice_banner.dart';
import '../../../core/widgets/text_fields_dialog.dart';
import '../../../models/app_user.dart';
import '../../../models/map_reference.dart';
import '../../../models/pipe_network.dart';
import '../../../models/pipe_segment.dart';
import '../../../models/risk_zone.dart';
import '../../authentication/application/auth_providers.dart';
import '../../hse_risk/application/hse_service.dart';
import '../../network_map/application/network_service.dart';
import '../../sites/application/site_providers.dart';
import 'arkit_overlay_view.dart';

enum ArAvailability { supported, unsupportedPlatform, unsupportedDevice }

/// ARKit on iOS. Android: no maintained ARCore plugin for this Flutter
/// version (see docs/AR.md).
final arAvailabilityProvider = FutureProvider<ArAvailability>((ref) async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) return ArAvailability.unsupportedPlatform;
  try {
    return await ARKitPlugin.checkConfiguration(ARKitConfiguration.worldTracking)
        ? ArAvailability.supported
        : ArAvailability.unsupportedDevice;
  } catch (_) {
    return ArAvailability.unsupportedDevice;
  }
});

class ArViewScreen extends ConsumerStatefulWidget {
  const ArViewScreen({super.key});

  @override
  ConsumerState<ArViewScreen> createState() => _ArViewScreenState();
}

class _ArViewScreenState extends ConsumerState<ArViewScreen> {
  final ArSession _session = ArSession();

  Future<void> _onFloorTap(Vector3 w, String siteId) async {
    final markerAt = _session.onFloorTap(w);
    setState(() {});
    if (markerAt == null || !mounted) return;
    final l10n = context.l10n;
    final v = await showTextFieldsDialog(context,
        title: l10n.newReferencePoint,
        intro: 'x = ${markerAt.x.toStringAsFixed(2)} m · y = ${markerAt.y.toStringAsFixed(2)} m',
        fields: [DialogField(l10n.referenceName, required: true)]);
    if (v == null) return;
    await ref.read(networkServiceProvider).addReference(siteId, v.first, markerAt, description: l10n.markerFromAr);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final site = ref.watch(currentSiteProvider).value;
    final availability = ref.watch(arAvailabilityProvider);
    if (site == null) {
      return Scaffold(appBar: AppBar(title: Text(l10n.moduleAr)), body: Center(child: Text(l10n.selectSiteFirst)));
    }
    final sid = site.meta.id;
    final refs = ref.watch(siteReferencesProvider(sid)).value ?? const <MapReference>[];
    final networks = ref.watch(siteNetworksProvider(sid)).value ?? const <PipeNetwork>[];
    final segments = ref.watch(siteSegmentsProvider(sid)).value ?? const <PipeSegment>[];
    final zones = ref.watch(siteZonesProvider(sid)).value ?? const <RiskZone>[];
    final user = ref.watch(currentUserProvider);
    final al = _session.alignment;
    final scene = al == null
        ? null
        : buildArScene(
            alignment: al,
            networks: networks,
            zones: zones,
            runStatuses: {
              for (final n in networks) n.meta.id: [for (final e in NetworkService.evidence(n, segments)) e.status],
            },
          );

    return Scaffold(
      appBar: AppBar(title: Text(l10n.moduleAr)),
      body: Column(children: [
        Container(
          width: double.infinity,
          color: AppColors.navy,
          padding: const EdgeInsets.all(10),
          child: Text(l10n.arDisclaimer, key: const Key('ar.disclaimer'), style: const TextStyle(color: Colors.white, fontSize: 12)),
        ),
        Expanded(
          child: switch (availability) {
            AsyncData(value: ArAvailability.supported) => _supported(context, sid, refs, scene, user),
            AsyncData(:final value) => _unsupported(context, value, networks.length, zones.where((z) => z.isOpen).length),
            _ => const Center(child: CircularProgressIndicator()),
          },
        ),
      ]),
    );
  }

  Widget _unsupported(BuildContext context, ArAvailability a, int networks, int zones) {
    final l10n = context.l10n;
    return ListView(padding: const EdgeInsets.all(16), children: [
      NoticeBanner(
        key: const Key('ar.unsupported'),
        kind: NoticeKind.info,
        title: l10n.arUnavailableTitle,
        message: a == ArAvailability.unsupportedPlatform ? l10n.arUnavailablePlatform : l10n.arUnavailableDevice,
      ),
      const SizedBox(height: 12),
      Text(l10n.arWouldShow(networks, zones)),
      const SizedBox(height: 12),
      _Legend(),
      const SizedBox(height: 16),
      FilledButton.icon(
        onPressed: () => context.push(AppRoutes.map),
        icon: const Icon(Icons.map_outlined),
        label: Text(l10n.openNetworkMap),
      ),
    ]);
  }

  Widget _supported(BuildContext context, String sid, List<MapReference> refs, ArScene? scene, AppUser? user) {
    final l10n = context.l10n;
    final s = _session;
    if (s.step == ArStep.chooseReferences) {
      return ListView(padding: const EdgeInsets.all(16), children: [
        Text(l10n.arChooseReferences, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 6),
        Text(l10n.arChooseReferencesHelp),
        if (refs.length < ArSession.minAnchors)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: NoticeBanner(kind: NoticeKind.info, message: l10n.arNeedReferences),
          ),
        for (final r in refs)
          CheckboxListTile(
            value: s.selected.contains(r),
            onChanged: (_) => setState(() => s.toggle(r)),
            title: Text(r.name),
            subtitle: Text('(${r.point.x.toStringAsFixed(1)} ; ${r.point.y.toStringAsFixed(1)})', textDirection: TextDirection.ltr),
          ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: s.canStartAlignment ? () => setState(s.startAlignment) : null,
          child: Text(l10n.arStartAlignment),
        ),
      ]);
    }
    final next = s.nextReference;
    final al = s.alignment;
    return Stack(children: [
      Positioned.fill(
        child: ArkitOverlayView(
          scene: scene,
          anchors: [for (final a in s.anchors) a.world],
          onFloorTap: (w) => _onFloorTap(w, sid),
        ),
      ),
      Positioned(
        left: 8,
        right: 8,
        bottom: 8,
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (s.step == ArStep.align && next != null) Text(l10n.arTapReference(next.name)),
              if (s.step == ArStep.placeMarker) Text(l10n.arTapMarker),
              if (al != null)
                Text(
                  l10n.arAlignmentQuality((al.rmsErrorMeters * 100).toStringAsFixed(0), al.anchorCount),
                  style: TextStyle(color: s.isReliable ? AppColors.green : AppColors.red, fontWeight: FontWeight.w700),
                ),
              if (al != null && !s.isReliable) Text(l10n.arAlignmentPoor, style: const TextStyle(color: AppColors.red)),
              if (al != null) _Legend(),
              Wrap(spacing: 8, children: [
                if (s.step == ArStep.align)
                  TextButton(onPressed: s.anchors.isEmpty ? null : () => setState(s.undoAnchor), child: Text(l10n.undo)),
                if (al != null && Permissions.canConfirmNetworks(user))
                  TextButton(onPressed: () => setState(s.startMarker), child: Text(l10n.arPlaceMarker)),
                TextButton(onPressed: () => setState(s.reset), child: Text(l10n.arRealign)),
              ]),
            ]),
          ),
        ),
      ),
    ]);
  }
}

class _Legend extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    Widget row(ArOverlayKind k, String label) => Row(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 18, height: 5, color: arColor(k)),
          const SizedBox(width: 6),
          Text(label, style: Theme.of(context).textTheme.labelSmall),
        ]);
    return Wrap(spacing: 12, runSpacing: 4, children: [
      row(ArOverlayKind.estimated, l10n.arEstimated),
      row(ArOverlayKind.documented, l10n.statusDocumented),
      row(ArOverlayKind.verified, l10n.statusPhysicallyVerified),
      row(ArOverlayKind.risk, l10n.arRiskAreas),
    ]);
  }
}
