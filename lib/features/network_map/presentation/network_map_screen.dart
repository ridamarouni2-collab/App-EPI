import 'dart:ui' as ui;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../app/theme.dart';
import '../../../core/backend/repository_providers.dart';
import '../../../core/utils/geometry.dart';
import '../../../core/utils/l10n_extensions.dart';
import '../../../core/utils/permissions.dart';
import '../../../core/widgets/notice_banner.dart';
import '../../../core/widgets/status_chip.dart';
import '../../../core/widgets/text_fields_dialog.dart';
import '../../../models/geo.dart';
import '../../../models/map_reference.dart';
import '../../../models/pipe_enums.dart';
import '../../../models/pipe_network.dart';
import '../../../models/pipe_segment.dart';
import '../../../models/risk_zone.dart';
import '../../../models/site.dart';
import '../../../models/site_drawing.dart';
import '../../../models/verification_status.dart';
import '../../../repositories/media_storage_repository.dart';
import '../../authentication/application/auth_providers.dart';
import '../../hse_risk/application/hse_service.dart';
import '../../hse_risk/presentation/hse_widgets.dart';
import '../../scanner/application/scan_providers.dart';
import '../../sites/application/site_providers.dart';
import '../application/network_service.dart';
import 'evidence_fields.dart';
import 'gps_map_view.dart';
import 'local_map_view.dart';

final drawingImageProvider = FutureProvider.family<ui.Image, String>((ref, path) async {
  final bytes = await ref.watch(mediaBytesProvider(path).future);
  final codec = await ui.instantiateImageCodec(bytes);
  return (await codec.getNextFrame()).image;
});

enum _Mode { browse, drawRoute, addReference, drawZone, drillCheck }

class NetworkMapScreen extends ConsumerStatefulWidget {
  const NetworkMapScreen({super.key, this.initialNetworkId, this.initialMode});

  final String? initialNetworkId;

  /// `zone` (draw a risk zone) or `drill` (check a drilling point).
  final String? initialMode;

  @override
  ConsumerState<NetworkMapScreen> createState() => _NetworkMapScreenState();
}

class _NetworkMapScreenState extends ConsumerState<NetworkMapScreen> {
  CoordinateSystem _system = CoordinateSystem.localSite;
  _Mode _mode = _Mode.browse;
  MapLayers _layers = const MapLayers();
  String? _selectedId;
  int? _selectedSegment;
  String? _drawingId;
  List<RoutePoint> _draft = [];
  bool _busy = false;
  MapFrame? _frame;
  CoordinateSystem? _frameSystem;

  /// The canvas frame only changes when content falls outside it, so the
  /// view never jumps while the user is drawing.
  MapFrame _stableFrame(List<RoutePoint> pts) {
    final f = _frame;
    final inside =
        f != null &&
        _frameSystem == _system &&
        pts.every((p) => p.x > f.minX + 1 && p.x < f.maxX - 1 && p.y > f.minY + 1 && p.y < f.maxY - 1);
    if (inside) return f;
    final grown = MapFrame.around([
      ...pts,
      if (f != null && _frameSystem == _system) ...[
        RoutePoint(f.minX + 5, f.minY + 5),
        RoutePoint(f.maxX - 5, f.maxY - 5),
      ],
    ]);
    _frame = grown;
    _frameSystem = _system;
    return grown;
  }

  @override
  void initState() {
    super.initState();
    _selectedId = widget.initialNetworkId;
    _mode = switch (widget.initialMode) {
      'zone' => _Mode.drawZone,
      'drill' => _Mode.drillCheck,
      _ => _Mode.browse,
    };
  }

  RoutePoint? _drillPoint;

  Future<void> _checkDrill(RoutePoint p, List<RiskZone> zones, List<PipeNetwork> networks) async {
    setState(() => _drillPoint = p);
    final result = HseService.check(p, zones, networks);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _DrillResultSheet(point: p, result: result),
    );
  }

  Future<void> _finishZone(Site site) async {
    final l10n = context.l10n;
    final r = await showDialog<_ZoneInput>(context: context, builder: (_) => const _ZoneDialog(corridor: false));
    if (r == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final z = await ref
          .read(hseServiceProvider)
          .createPolygonZone(
            siteId: site.meta.id,
            code: r.code,
            name: r.name,
            type: r.type,
            level: r.level,
            polygon: _draft,
            comments: r.comments,
          );
      _snack(l10n.zoneCreated(z.code));
      setState(() {
        _mode = _Mode.browse;
        _draft = [];
      });
    } catch (e) {
      _snack(errorMessage(l10n, e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _corridor(PipeNetwork n) async {
    final l10n = context.l10n;
    final r = await showDialog<_ZoneInput>(
      context: context,
      builder: (_) =>
          _ZoneDialog(corridor: true, defaultCode: 'NP-${n.pipeId}', defaultName: l10n.corridorDefaultName(n.pipeId)),
    );
    if (r == null || !mounted) return;
    try {
      final z = await ref
          .read(hseServiceProvider)
          .createCorridorZone(
            network: n,
            code: r.code,
            name: r.name,
            level: r.level,
            bufferMeters: r.buffer!,
            comments: r.comments,
          );
      _snack(l10n.zoneCreated(z.code));
    } catch (e) {
      _snack(errorMessage(l10n, e), error: true);
    }
  }

  void _snack(String m, {bool error = false}) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(m), backgroundColor: error ? AppColors.red : null));

  static RoutePoint _snap(RoutePoint p) => RoutePoint((p.x * 10).roundToDouble() / 10, (p.y * 10).roundToDouble() / 10);

  Future<void> _newNetwork(Site site) async {
    final created = await context.push<PipeNetwork>(AppRoutes.newNetwork(site.meta.id, _system));
    if (created == null || !mounted) return;
    setState(() {
      _selectedId = created.meta.id;
      _mode = _Mode.drawRoute;
      _draft = [];
    });
  }

  void _startRouteEdit(PipeNetwork n) => setState(() {
    _mode = _Mode.drawRoute;
    _draft = [...n.routeCoordinates];
    _selectedSegment = null;
  });

  Future<void> _finishRoute(PipeNetwork n) async {
    final l10n = context.l10n;
    setState(() => _busy = true);
    try {
      await ref.read(networkServiceProvider).saveRoute(n, _draft);
      _snack(l10n.routeSaved);
      setState(() {
        _mode = _Mode.browse;
        _draft = [];
      });
    } catch (e) {
      _snack(errorMessage(l10n, e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _addReferenceAt(Site site, RoutePoint p) async {
    final l10n = context.l10n;
    final values = await showTextFieldsDialog(
      context,
      title: l10n.newReferencePoint,
      intro: 'x = ${p.x.toStringAsFixed(1)} m · y = ${p.y.toStringAsFixed(1)} m',
      okKey: const Key('ref.save'),
      fields: [
        DialogField(l10n.referenceName, key: const Key('ref.name'), hint: l10n.referenceNameHint, required: true),
        DialogField(l10n.commentLabel),
      ],
    );
    if (values != null) {
      try {
        await ref.read(networkServiceProvider).addReference(site.meta.id, values[0], p, description: values[1]);
        _snack(l10n.referenceSaved);
      } catch (e) {
        _snack(errorMessage(l10n, e), error: true);
      }
    }
    if (mounted) setState(() => _mode = _Mode.browse);
  }

  Future<void> _importDrawing(Site site) async {
    final l10n = context.l10n;
    final file = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (file == null || !mounted) return;
    final bytes = await file.readAsBytes();
    final type = MediaPolicy.sniff(bytes) ?? '';
    if (!mounted) return;
    final values = await showTextFieldsDialog(
      context,
      title: l10n.importDrawing,
      fields: [
        DialogField(l10n.drawingName, initial: file.name.split('.').first, required: true),
        DialogField(l10n.drawingNumber),
        DialogField(l10n.drawingRevision),
      ],
    );
    if (values == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final d = await ref
          .read(networkServiceProvider)
          .importDrawing(
            siteId: site.meta.id,
            bytes: bytes,
            contentType: type,
            name: values[0],
            drawingNumber: values[1],
            revision: values[2],
          );
      if (mounted) await context.push(AppRoutes.calibrateDrawing(site.meta.id, d.meta.id));
      if (mounted) setState(() => _drawingId = d.meta.id);
    } catch (e) {
      _snack(errorMessage(l10n, e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _editSegment(PipeNetwork n, int index, SegmentEvidence ev) async {
    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _SegmentEvidenceSheet(network: n, index: index, evidence: ev),
    );
    if (result == true && mounted) _snack(context.l10n.segmentSaved);
  }

  void _onTap(
    Site site,
    List<PipeNetwork> networks,
    List<RiskZone> zones,
    MapFrame frame,
    RoutePoint local,
    Offset canvas,
    double zoom,
  ) {
    switch (_mode) {
      case _Mode.drawZone:
        setState(() => _draft = [..._draft, _snap(local)]);
      case _Mode.drillCheck:
        _checkDrill(_snap(local), zones, networks);
      case _Mode.drawRoute:
        if (_draft.length < PipeNetwork.maxRoutePoints) setState(() => _draft = [..._draft, _snap(local)]);
      case _Mode.addReference:
        _addReferenceAt(site, _snap(local));
      case _Mode.browse:
        final hit = hitTestNetworks(frame, networks, canvas, 16 / zoom);
        setState(() {
          _selectedId = hit?.$1;
          _selectedSegment = hit?.$2;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final site = ref.watch(currentSiteProvider).value;
    final user = ref.watch(currentUserProvider);
    if (site == null) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.networkMapTitle)),
        body: Center(
          child: TextButton.icon(
            onPressed: () => context.push(AppRoutes.sites),
            icon: const Icon(Icons.factory_outlined),
            label: Text(l10n.selectSite),
          ),
        ),
      );
    }
    final sid = site.meta.id;
    final allNetworks = ref.watch(siteNetworksProvider(sid)).value ?? const <PipeNetwork>[];
    final segments = ref.watch(siteSegmentsProvider(sid)).value ?? const <PipeSegment>[];
    final refs = ref.watch(siteReferencesProvider(sid)).value ?? const <MapReference>[];
    final drawings = ref.watch(siteDrawingsProvider(sid)).value ?? const <SiteDrawing>[];
    final zones = (ref.watch(siteZonesProvider(sid)).value ?? const <RiskZone>[])
        .where((z) => z.coordinateSystem == _system)
        .toList();
    final networks = allNetworks.where((n) => n.coordinateSystem == _system).toList();
    final selected = allNetworks.where((n) => n.meta.id == _selectedId).firstOrNull;
    final calibrated = drawings.where((d) => d.isCalibrated).toList();
    final drawing = calibrated.where((d) => d.meta.id == _drawingId).firstOrNull ?? calibrated.firstOrNull;
    final drawingImage = drawing == null ? null : ref.watch(drawingImageProvider(drawing.storagePath)).value;
    final evidence = {for (final n in networks) n.meta.id: NetworkService.evidence(n, segments)};
    final canDocs = Permissions.canConfirmNetworks(user);
    final shownDraft = _mode == _Mode.drawRoute || _mode == _Mode.drawZone ? _draft : null;
    final hasBottom =
        _mode == _Mode.drawZone || (selected != null && (_mode == _Mode.drawRoute || _mode == _Mode.browse));
    final canHse = HseService.canManage(user);

    final framePoints = <RoutePoint>[
      for (final n in networks) ...n.routeCoordinates,
      for (final r in refs) r.point,
      ..._draft,
      if (drawing != null) ..._drawingCorners(drawing),
      for (final z in zones) ...z.polygon,
      for (final z in zones) ...z.corridorRoute,
    ];
    final frame = _stableFrame(framePoints);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.networkMapTitle),
        actions: [
          IconButton(
            key: const Key('map.list'),
            tooltip: l10n.networksListTitle,
            icon: const Icon(Icons.list_alt),
            onPressed: () => context.push(AppRoutes.networks),
          ),
          PopupMenuButton<String>(
            key: const Key('map.layers'),
            tooltip: l10n.layers,
            icon: const Icon(Icons.layers_outlined),
            onSelected: (v) => setState(
              () => _layers = switch (v) {
                'drawing' => _layers.copyWith(drawing: !_layers.drawing),
                'references' => _layers.copyWith(references: !_layers.references),
                'zones' => _layers.copyWith(zones: !_layers.zones),
                _ => _layers.copyWith(rejected: !_layers.rejected),
              },
            ),
            itemBuilder: (_) => [
              CheckedPopupMenuItem(value: 'drawing', checked: _layers.drawing, child: Text(l10n.layerDrawing)),
              CheckedPopupMenuItem(value: 'references', checked: _layers.references, child: Text(l10n.layerReferences)),
              CheckedPopupMenuItem(value: 'rejected', checked: _layers.rejected, child: Text(l10n.layerRejected)),
              CheckedPopupMenuItem(value: 'zones', checked: _layers.zones, child: Text(l10n.layerZones)),
            ],
          ),
        ],
      ),
      // Hidden while a panel is open so it never covers the panel's actions.
      floatingActionButton: _mode == _Mode.browse && selected == null
          ? _AddMenu(
              canDocs: canDocs,
              canHse: canHse,
              local: _system == CoordinateSystem.localSite,
              onZone: () => setState(() {
                _mode = _Mode.drawZone;
                _draft = [];
              }),
              onDrill: () => setState(() => _mode = _Mode.drillCheck),
              onNetwork: () => _newNetwork(site),
              onReference: () => setState(() => _mode = _Mode.addReference),
              onDrawing: () => _importDrawing(site),
            )
          : null,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: Row(
              children: [
                Expanded(
                  child: SegmentedButton<CoordinateSystem>(
                    segments: [
                      ButtonSegment(
                        value: CoordinateSystem.localSite,
                        icon: const Icon(Icons.grid_4x4),
                        label: Text(l10n.modeLocal),
                      ),
                      ButtonSegment(
                        value: CoordinateSystem.wgs84,
                        icon: const Icon(Icons.public),
                        label: Text(l10n.modeGps),
                      ),
                    ],
                    selected: {_system},
                    onSelectionChanged: _mode == _Mode.browse
                        ? (s) => setState(() {
                            _system = s.first;
                            _selectedId = null;
                          })
                        : null,
                  ),
                ),
                if (_system == CoordinateSystem.localSite && calibrated.length > 1)
                  PopupMenuButton<String>(
                    tooltip: l10n.layerDrawing,
                    icon: const Icon(Icons.map_outlined),
                    onSelected: (id) => setState(() => _drawingId = id),
                    itemBuilder: (_) => [
                      for (final d in calibrated)
                        CheckedPopupMenuItem(
                          value: d.meta.id,
                          checked: d.meta.id == drawing?.meta.id,
                          child: Text(d.auditLabel),
                        ),
                    ],
                  ),
              ],
            ),
          ),
          Expanded(
            child: Stack(
              children: [
                Positioned.fill(
                  child: _system == CoordinateSystem.localSite
                      ? LocalMapView(
                          key: ValueKey('local-${frame.minX}-${frame.minY}-${frame.maxX}-${frame.maxY}'),
                          frame: frame,
                          onTap: (local, canvas, zoom) => _onTap(site, networks, zones, frame, local, canvas, zoom),
                          painterBuilder: () => LocalMapPainter(
                            frame: frame,
                            networks: networks,
                            evidence: evidence,
                            references: refs,
                            layers: _layers,
                            dark: Theme.of(context).brightness == Brightness.dark,
                            labels: (l10n.startShort, l10n.endShort),
                            drawing: drawing != null && drawingImage != null
                                ? DrawingLayer(drawing, drawingImage)
                                : null,
                            selectedNetworkId: _selectedId,
                            selectedSegment: _selectedSegment,
                            draft: shownDraft,
                            draftClosed: _mode == _Mode.drawZone,
                            zones: zones,
                            drillPoint: _mode == _Mode.drillCheck ? _drillPoint : null,
                          ),
                        )
                      : GoogleMapsConfig.enabled
                      ? GpsMapView(
                          networks: networks,
                          draft: shownDraft,
                          selectedNetworkId: _selectedId,
                          initial: site.location,
                          onTap: (p) {
                            if (_mode == _Mode.drawRoute) setState(() => _draft = [..._draft, p]);
                          },
                          onSelect: (id) => setState(() => _selectedId = id),
                        )
                      : Padding(
                          padding: const EdgeInsets.all(16),
                          child: Align(
                            alignment: Alignment.topCenter,
                            child: NoticeBanner(
                              key: const Key('map.gpsUnavailable'),
                              kind: NoticeKind.info,
                              title: l10n.gpsMapUnavailableTitle,
                              message: l10n.gpsMapUnavailableBody,
                            ),
                          ),
                        ),
                ),
                // Overlays float above the map so its viewport never resizes
                // (the map must not move under the user's finger).
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_mode == _Mode.drawRoute)
                        _ModeBanner(message: l10n.drawRouteHint, color: AppColors.orange)
                      else if (_mode == _Mode.drawZone)
                        _ModeBanner(message: l10n.drawZoneHint, color: AppColors.red)
                      else if (_mode == _Mode.drillCheck)
                        _ModeBanner(
                          key: const Key('map.drillBanner'),
                          message: l10n.drillCheckHint,
                          color: AppColors.red,
                          onCancel: () => setState(() {
                            _mode = _Mode.browse;
                            _drillPoint = null;
                          }),
                        )
                      else if (_mode == _Mode.addReference)
                        _ModeBanner(
                          message: l10n.addReferenceHint,
                          color: AppColors.documentedBlue,
                          onCancel: () => setState(() => _mode = _Mode.browse),
                        ),
                      for (final d in drawings.where((d) => !d.isCalibrated))
                        if (canDocs)
                          Material(
                            child: ListTile(
                              dense: true,
                              leading: const Icon(Icons.straighten, color: AppColors.orange),
                              title: Text(l10n.drawingNotCalibrated(d.name)),
                              trailing: TextButton(
                                onPressed: () => context.push(AppRoutes.calibrateDrawing(sid, d.meta.id)),
                                child: Text(l10n.calibrate),
                              ),
                            ),
                          ),
                    ],
                  ),
                ),
                if (!hasBottom)
                  PositionedDirectional(
                    start: 8,
                    bottom: 8,
                    child: StatusLegend(labels: {for (final s in VerificationStatus.values) s: s.label(l10n)}),
                  ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_mode == _Mode.drawZone)
                        _ZoneToolbar(
                          points: _draft.length,
                          onUndo: _draft.isEmpty
                              ? null
                              : () => setState(() => _draft = _draft.sublist(0, _draft.length - 1)),
                          onCancel: () => setState(() {
                            _mode = _Mode.browse;
                            _draft = [];
                          }),
                          onFinish: _draft.length >= 3 && !_busy ? () => _finishZone(site) : null,
                        )
                      else if (_mode == _Mode.drawRoute && selected != null)
                        _RouteToolbar(
                          points: _draft,
                          system: selected.coordinateSystem,
                          onUndo: _draft.isEmpty
                              ? null
                              : () => setState(() => _draft = _draft.sublist(0, _draft.length - 1)),
                          onCancel: () => setState(() {
                            _mode = _Mode.browse;
                            _draft = [];
                          }),
                          onFinish: _draft.length >= 2 && !_busy ? () => _finishRoute(selected) : null,
                          onAddGps: selected.coordinateSystem == CoordinateSystem.wgs84
                              ? () async {
                                  final fix = await ref.read(locationServiceProvider).currentFix();
                                  if (!mounted) return;
                                  if (fix.position == null) {
                                    _snack(fix.failure!.message(this.context.l10n), error: true);
                                  } else {
                                    setState(
                                      () => _draft = [
                                        ..._draft,
                                        RoutePoint(fix.position!.longitude, fix.position!.latitude),
                                      ],
                                    );
                                  }
                                }
                              : null,
                        )
                      else if (_mode == _Mode.browse && selected != null)
                        _NetworkPanel(
                          network: selected,
                          evidence: NetworkService.evidence(selected, segments),
                          detached: NetworkService.detached(selected, segments),
                          selectedSegment: _selectedSegment,
                          canEdit: Permissions.canEditNetwork(user, selected),
                          onClose: () => setState(() {
                            _selectedId = null;
                            _selectedSegment = null;
                          }),
                          onEditInfo: () => context.push(AppRoutes.editNetwork(sid, selected.meta.id)),
                          onEditRoute: () => _startRouteEdit(selected),
                          onEditSegment: (i, ev) => _editSegment(selected, i, ev),
                          onCorridor: canHse && selected.routeCoordinates.length >= 2
                              ? () => _corridor(selected)
                              : null,
                        ),
                    ],
                  ),
                ),
                if (_busy)
                  const Positioned.fill(
                    child: ColoredBox(
                      color: Color(0x33000000),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static List<RoutePoint> _drawingCorners(SiteDrawing d) {
    final t = DrawingTransform.fromCalibration(d.calibration!);
    final w = d.widthPx.toDouble(), h = d.heightPx.toDouble();
    return [t.toLocal(0, 0), t.toLocal(w, 0), t.toLocal(0, h), t.toLocal(w, h)];
  }
}

class _ModeBanner extends StatelessWidget {
  const _ModeBanner({super.key, required this.message, required this.color, this.onCancel});
  final String message;
  final Color color;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    color: color.withValues(alpha: 0.15),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    child: Row(
      children: [
        Expanded(child: Text(message)),
        if (onCancel != null) TextButton(onPressed: onCancel, child: Text(context.l10n.cancel)),
      ],
    ),
  );
}

class _AddMenu extends StatelessWidget {
  const _AddMenu({
    required this.canDocs,
    required this.canHse,
    required this.onZone,
    required this.onDrill,
    required this.local,
    required this.onNetwork,
    required this.onReference,
    required this.onDrawing,
  });

  final bool canDocs;
  final bool canHse;
  final VoidCallback onZone;
  final VoidCallback onDrill;
  final bool local;
  final VoidCallback onNetwork;
  final VoidCallback onReference;
  final VoidCallback onDrawing;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (!local) {
      return FloatingActionButton.extended(
        key: const Key('map.newNetwork'),
        onPressed: onNetwork,
        icon: const Icon(Icons.timeline),
        label: Text(l10n.newNetwork),
      );
    }
    return PopupMenuButton<int>(
      key: const Key('map.add'),
      onSelected: (v) => [onNetwork, onReference, onDrawing, onZone, onDrill][v](),
      itemBuilder: (_) => [
        PopupMenuItem(
          value: 0,
          key: const Key('map.add.network'),
          child: ListTile(leading: const Icon(Icons.timeline), title: Text(l10n.newNetwork)),
        ),
        if (canDocs) ...[
          PopupMenuItem(
            value: 1,
            key: const Key('map.add.reference'),
            child: ListTile(leading: const Icon(Icons.change_history), title: Text(l10n.newReferencePoint)),
          ),
          PopupMenuItem(
            value: 2,
            key: const Key('map.add.drawing'),
            child: ListTile(leading: const Icon(Icons.upload_file), title: Text(l10n.importDrawing)),
          ),
        ],
        if (canHse)
          PopupMenuItem(
            value: 3,
            key: const Key('map.add.zone'),
            child: ListTile(
              leading: const Icon(Icons.dangerous_outlined, color: AppColors.red),
              title: Text(l10n.newZone),
            ),
          ),
        PopupMenuItem(
          value: 4,
          key: const Key('map.add.drill'),
          child: ListTile(leading: const Icon(Icons.hardware), title: Text(l10n.checkDrillingPoint)),
        ),
      ],
      child: IgnorePointer(
        child: FloatingActionButton.extended(onPressed: () {}, icon: const Icon(Icons.add), label: Text(l10n.add)),
      ),
    );
  }
}

class _RouteToolbar extends StatelessWidget {
  const _RouteToolbar({
    required this.points,
    required this.system,
    required this.onUndo,
    required this.onCancel,
    required this.onFinish,
    this.onAddGps,
  });

  final List<RoutePoint> points;
  final CoordinateSystem system;
  final VoidCallback? onUndo;
  final VoidCallback onCancel;
  final VoidCallback? onFinish;
  final VoidCallback? onAddGps;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final len = routeLengthMeters(points, system);
    final last = points.isEmpty ? null : points.last;
    return Material(
      elevation: 8,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${l10n.routePoints(points.length)} · ${l10n.lengthLabel} ${len.toStringAsFixed(1)} m'
                '${last == null || system == CoordinateSystem.wgs84 ? '' : ' · (${last.x.toStringAsFixed(1)} ; ${last.y.toStringAsFixed(1)})'}',
                key: const Key('route.summary'),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  IconButton(
                    key: const Key('route.undo'),
                    tooltip: l10n.undo,
                    onPressed: onUndo,
                    icon: const Icon(Icons.undo),
                  ),
                  if (onAddGps != null)
                    IconButton(tooltip: l10n.addMyPosition, onPressed: onAddGps, icon: const Icon(Icons.my_location)),
                  const Spacer(),
                  TextButton(onPressed: onCancel, child: Text(l10n.cancel)),
                  const SizedBox(width: 8),
                  FilledButton(
                    key: const Key('route.finish'),
                    style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
                    onPressed: onFinish,
                    child: Text(l10n.saveRoute),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NetworkPanel extends StatelessWidget {
  const _NetworkPanel({
    required this.network,
    required this.evidence,
    required this.detached,
    required this.selectedSegment,
    required this.canEdit,
    required this.onClose,
    required this.onEditInfo,
    required this.onEditRoute,
    required this.onEditSegment,
    this.onCorridor,
  });

  /// HSE / admin: create a no-drill corridor around this route.
  final VoidCallback? onCorridor;
  final PipeNetwork network;
  final List<SegmentEvidence> evidence;
  final List<PipeSegment> detached;
  final int? selectedSegment;
  final bool canEdit;
  final VoidCallback onClose;
  final VoidCallback onEditInfo;
  final VoidCallback onEditRoute;
  final void Function(int index, SegmentEvidence ev) onEditSegment;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final n = network;
    final muted = Theme.of(context).textTheme.bodySmall;
    final seg = selectedSegment;
    return Material(
      key: const Key('map.panel'),
      elevation: 8,
      child: SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 300),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      n.pipeId,
                      style: Theme.of(context).textTheme.titleMedium,
                      textDirection: TextDirection.ltr,
                    ),
                  ),
                  Pill(
                    label: n.verificationStatus.label(l10n),
                    color: n.verificationStatus.color,
                    icon: n.verificationStatus.icon,
                  ),
                  IconButton(tooltip: l10n.cancel, onPressed: onClose, icon: const Icon(Icons.close)),
                ],
              ),
              Text(
                [
                  n.material.label(l10n),
                  if (n.diameterMm != null) 'Ø ${n.diameterMm!.toStringAsFixed(0)} mm',
                  n.sourceType.label(l10n),
                  '${l10n.lengthLabel} ${routeLengthMeters(n.routeCoordinates, n.coordinateSystem).toStringAsFixed(1)} m',
                ].join(' · '),
                style: muted,
              ),
              Text(
                n.knownDepthMeters == null
                    ? l10n.depthUnknown
                    : l10n.depthDocumented(n.knownDepthMeters!.toStringAsFixed(2), n.depthReference ?? ''),
                style: muted,
              ),
              if (n.startLabel != null || n.endLabel != null)
                Text(
                  '${l10n.startShort} : ${n.startLabel ?? '—'} → ${l10n.endShort} : ${n.endLabel ?? '—'}',
                  style: muted,
                ),
              if (n.comments != null) Text(n.comments!, style: muted),
              if (n.routeCoordinates.length < 2)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(l10n.noRouteYet, style: const TextStyle(color: AppColors.orange)),
                ),
              if (seg != null && seg < evidence.length)
                Card(
                  margin: const EdgeInsets.only(top: 8),
                  child: ListTile(
                    key: const Key('map.segment'),
                    leading: Icon(Icons.linear_scale, color: evidence[seg].status.color),
                    title: Text(l10n.segmentN(seg + 1)),
                    subtitle: Text(
                      '${evidence[seg].status.label(l10n)} · ${evidence[seg].source.label(l10n)}'
                      '${evidence[seg].record == null ? ' (${l10n.inheritedFromNetwork})' : ''}',
                    ),
                    trailing: canEdit
                        ? TextButton(
                            key: const Key('map.segment.edit'),
                            onPressed: () => onEditSegment(seg, evidence[seg]),
                            child: Text(l10n.setEvidence),
                          )
                        : null,
                  ),
                ),
              if (detached.isNotEmpty)
                Text(l10n.detachedSegments(detached.length), style: const TextStyle(color: AppColors.orange)),
              if (canEdit)
                Wrap(
                  spacing: 8,
                  children: [
                    TextButton.icon(
                      key: const Key('map.editInfo'),
                      onPressed: onEditInfo,
                      icon: const Icon(Icons.edit_outlined),
                      label: Text(l10n.editNetwork),
                    ),
                    TextButton.icon(
                      key: const Key('map.editRoute'),
                      onPressed: onEditRoute,
                      icon: const Icon(Icons.timeline),
                      label: Text(l10n.editRoute),
                    ),
                    if (onCorridor != null)
                      TextButton.icon(
                        key: const Key('map.corridor'),
                        onPressed: onCorridor,
                        icon: const Icon(Icons.dangerous_outlined, color: AppColors.red),
                        label: Text(l10n.createCorridor),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SegmentEvidenceSheet extends ConsumerStatefulWidget {
  const _SegmentEvidenceSheet({required this.network, required this.index, required this.evidence});
  final PipeNetwork network;
  final int index;
  final SegmentEvidence evidence;

  @override
  ConsumerState<_SegmentEvidenceSheet> createState() => _SegmentEvidenceSheetState();
}

class _SegmentEvidenceSheetState extends ConsumerState<_SegmentEvidenceSheet> {
  final _form = GlobalKey<FormState>();
  late SourceType _source = widget.evidence.source;
  late VerificationStatus _status = widget.evidence.status;
  late final _depth = TextEditingController(text: widget.evidence.record?.knownDepthMeters?.toString() ?? '');
  late final _depthRef = TextEditingController(text: widget.evidence.record?.depthReference ?? '');
  late final _comments = TextEditingController(text: widget.evidence.record?.comments ?? '');
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _depth.dispose();
    _depthRef.dispose();
    _comments.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final l10n = context.l10n;
    final user = ref.read(currentUserProvider);
    final choices = EvidenceFields.allowedStatuses(_source, Permissions.statusChoices(user));
    final depth = _source.canProvideDepth ? parseDepth(_depth.text) : null;
    setState(() => _saving = true);
    try {
      await ref
          .read(networkServiceProvider)
          .setSegmentEvidence(
            widget.network,
            widget.index,
            existing: widget.evidence.record,
            sourceType: _source,
            status: choices.contains(_status) ? _status : choices.first,
            knownDepthMeters: depth,
            depthReference: depth == null || _depthRef.text.trim().isEmpty ? null : _depthRef.text.trim(),
            comments: _comments.text.trim().isEmpty ? null : _comments.text.trim(),
          );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() => _error = errorMessage(l10n, e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Form(
        key: _form,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '${widget.network.pipeId} · ${l10n.segmentN(widget.index + 1)}',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              EvidenceFields(
                source: _source,
                status: _status,
                statusChoices: Permissions.statusChoices(ref.watch(currentUserProvider)),
                depth: _depth,
                depthReference: _depthRef,
                onSource: (s) => setState(() => _source = s),
                onStatus: (s) => setState(() => _status = s),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _comments,
                decoration: InputDecoration(labelText: l10n.commentLabel),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                NoticeBanner(kind: NoticeKind.danger, message: _error!),
              ],
              const SizedBox(height: 16),
              FilledButton(key: const Key('segment.save'), onPressed: _saving ? null : _save, child: Text(l10n.save)),
            ],
          ),
        ),
      ),
    );
  }
}

class _ZoneToolbar extends StatelessWidget {
  const _ZoneToolbar({required this.points, required this.onUndo, required this.onCancel, required this.onFinish});
  final int points;
  final VoidCallback? onUndo;
  final VoidCallback onCancel;
  final VoidCallback? onFinish;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Material(
      elevation: 8,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          child: Row(
            children: [
              IconButton(
                key: const Key('zone.undo'),
                tooltip: l10n.undo,
                onPressed: onUndo,
                icon: const Icon(Icons.undo),
              ),
              Expanded(child: Text(l10n.routePoints(points), key: const Key('zone.summary'))),
              TextButton(onPressed: onCancel, child: Text(l10n.cancel)),
              FilledButton(
                key: const Key('zone.finish'),
                style: FilledButton.styleFrom(minimumSize: const Size(0, 44), backgroundColor: AppColors.red),
                onPressed: onFinish,
                child: Text(l10n.createZone),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ZoneInput {
  const _ZoneInput(this.code, this.name, this.type, this.level, this.buffer, this.comments);
  final String code;
  final String name;
  final RiskZoneType type;
  final RiskLevel level;
  final double? buffer;
  final String comments;
}

class _ZoneDialog extends StatefulWidget {
  const _ZoneDialog({required this.corridor, this.defaultCode = '', this.defaultName = ''});
  final bool corridor;
  final String defaultCode;
  final String defaultName;

  @override
  State<_ZoneDialog> createState() => _ZoneDialogState();
}

class _ZoneDialogState extends State<_ZoneDialog> {
  final _form = GlobalKey<FormState>();
  late final _code = TextEditingController(text: widget.defaultCode);
  late final _name = TextEditingController(text: widget.defaultName);
  final _buffer = TextEditingController(text: '1.5');
  final _comments = TextEditingController();
  RiskZoneType _type = RiskZoneType.drillingProhibited;
  RiskLevel _level = RiskLevel.high;

  @override
  void dispose() {
    for (final c in [_code, _name, _buffer, _comments]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    String? req(String? v) => (v ?? '').trim().isEmpty ? l10n.fieldRequired : null;
    return AlertDialog(
      title: Text(widget.corridor ? l10n.createCorridor : l10n.newZone),
      content: Form(
        key: _form,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                key: const Key('zone.code'),
                controller: _code,
                decoration: InputDecoration(labelText: l10n.zoneCode),
                validator: req,
              ),
              TextFormField(
                key: const Key('zone.name'),
                controller: _name,
                decoration: InputDecoration(labelText: l10n.zoneName),
                validator: req,
              ),
              if (!widget.corridor)
                DropdownButtonFormField<RiskZoneType>(
                  initialValue: _type,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: l10n.zoneTypeLabel),
                  items: [for (final t in RiskZoneType.values) DropdownMenuItem(value: t, child: Text(t.label(l10n)))],
                  onChanged: (v) => setState(() => _type = v!),
                ),
              DropdownButtonFormField<RiskLevel>(
                key: const Key('zone.level'),
                initialValue: _level,
                decoration: InputDecoration(labelText: l10n.riskLevelLabel),
                items: [for (final r in RiskLevel.values) DropdownMenuItem(value: r, child: Text(r.label(l10n)))],
                onChanged: (v) => setState(() => _level = v!),
              ),
              if (widget.corridor)
                TextFormField(
                  key: const Key('zone.buffer'),
                  controller: _buffer,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: l10n.bufferLabel,
                    suffixText: 'm',
                    helperText: l10n.bufferHelp,
                    helperMaxLines: 3,
                  ),
                  validator: (v) {
                    final b = parseNumber(v ?? '');
                    return b == null || b <= 0 || b > RiskZone.maxBufferMeters ? l10n.valBufferOutOfRange : null;
                  },
                ),
              TextFormField(
                controller: _comments,
                decoration: InputDecoration(labelText: l10n.commentLabel),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.cancel)),
        FilledButton(
          key: const Key('zone.save'),
          style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
          onPressed: () {
            if (!_form.currentState!.validate()) return;
            Navigator.pop(
              context,
              _ZoneInput(
                _code.text.trim(),
                _name.text.trim(),
                widget.corridor ? RiskZoneType.drillingProhibited : _type,
                _level,
                widget.corridor ? parseNumber(_buffer.text) : null,
                _comments.text,
              ),
            );
          },
          child: Text(l10n.save),
        ),
      ],
    );
  }
}

/// Result of a drilling check. Never says "safe": a clear result only
/// means nothing is recorded at this point.
class _DrillResultSheet extends StatelessWidget {
  const _DrillResultSheet({required this.point, required this.result});
  final RoutePoint point;
  final DrillCheckResult result;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: SingleChildScrollView(
        child: Column(
          key: const Key('drill.result'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${l10n.drillPoint} : x = ${point.x.toStringAsFixed(1)} m · y = ${point.y.toStringAsFixed(1)} m',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            if (result.hasWarning) ...[
              const DrillingWarning(),
              const SizedBox(height: 12),
              for (final z in result.zones)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.dangerous, color: z.riskLevel.color),
                  title: Text('${z.code} · ${z.name}'),
                  subtitle: Text('${z.zoneType.label(l10n)} · ${z.riskLevel.label(l10n)}'),
                ),
              for (final (n, d) in result.nearbyNetworks)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.timeline, color: n.verificationStatus.color),
                  title: Text(l10n.networkAtDistance(n.pipeId, d.toStringAsFixed(1))),
                  subtitle: Text(n.verificationStatus.label(l10n)),
                ),
            ] else
              NoticeBanner(
                key: const Key('drill.clear'),
                kind: NoticeKind.info,
                title: l10n.drillNothingRecordedTitle,
                message: l10n.drillNothingRecordedBody,
              ),
          ],
        ),
      ),
    );
  }
}
