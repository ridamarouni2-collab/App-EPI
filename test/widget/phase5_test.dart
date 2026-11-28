import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:underground_scan_ai/app/routes.dart';
import 'package:underground_scan_ai/core/backend/repository_providers.dart';
import 'package:underground_scan_ai/features/network_map/application/network_service.dart';
import 'package:underground_scan_ai/features/network_map/presentation/network_map_screen.dart';
import 'package:underground_scan_ai/features/network_map/presentation/networks_list_screen.dart';
import 'package:underground_scan_ai/models/geo.dart';
import 'package:underground_scan_ai/models/pipe_enums.dart';
import 'package:underground_scan_ai/models/pipe_network.dart';
import 'package:underground_scan_ai/models/record_meta.dart';
import 'package:underground_scan_ai/models/verification_status.dart';

import '../helpers.dart';
import 'phase3_test.dart' show overrides, containerOf;

Future<void> pick(WidgetTester tester, Key dropdown, String item) async {
  await tester.tap(find.byKey(dropdown));
  await tester.pumpAndSettle();
  await tester.tap(find.text(item).last);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('maintenance creates a network, draws its route and proves one segment', (tester) async {
    await pumpApp(tester, prefs: {'auth.demoSessionEmail': 'maintenance@demo.local'}, extraOverrides: overrides);
    final c = containerOf(tester);
    await tester.tap(find.byKey(const Key('module.map')));
    await tester.pumpAndSettle();
    expect(find.byType(NetworkMapScreen), findsOneWidget);
    expect(find.text('Vérifié physiquement'), findsOneWidget, reason: 'legend');

    await tester.tap(find.byKey(const Key('map.add')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('map.add.network')));
    await tester.pumpAndSettle();

    // Form: depth is locked for a visual observation.
    await tester.enterText(find.byKey(const Key('network.pipeId')), 'EF-PEHD-02');
    await pick(tester, const Key('network.material'), 'PEHD');
    await tester.enterText(find.byKey(const Key('network.diameter')), '63');
    final depthField = tester.widget<TextField>(find.descendant(of: find.byKey(const Key('evidence.depth')), matching: find.byType(TextField)));
    expect(depthField.enabled, isFalse);
    expect(find.textContaining('cette source ne permet pas de connaître la profondeur'), findsOneWidget);

    // Documented from a drawing: depth allowed but needs its reference.
    await pick(tester, const Key('evidence.source'), 'Plan / documentation');
    await tester.enterText(find.byKey(const Key('evidence.depth')), '0,8');
    await tester.tap(find.byKey(const Key('network.save')));
    await tester.pumpAndSettle();
    expect(find.text('Indiquez la référence de la profondeur (plan, rapport…).'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('evidence.depthRef')), 'Plan P-104 rév. C');
    await tester.tap(find.byKey(const Key('network.save')));
    await tester.pumpAndSettle();

    // Back on the map in route-drawing mode: tap three points.
    expect(find.textContaining('Touchez la carte pour ajouter les points'), findsOneWidget);
    final canvas = find.byKey(const Key('map.canvas'));
    final center = tester.getCenter(canvas);
    for (final d in [const Offset(-80, 40), const Offset(40, 40), const Offset(40, -60)]) {
      await tester.tapAt(center + d);
      await tester.pump();
    }
    expect(find.textContaining('3 points'), findsOneWidget);
    await tester.tap(find.byKey(const Key('route.undo')));
    await tester.pump();
    expect(find.textContaining('2 points'), findsOneWidget);
    await tester.tapAt(center + const Offset(40, -60));
    await tester.pump();
    await tester.tap(find.byKey(const Key('route.finish')));
    await tester.pumpAndSettle();
    expect(find.text('Tracé enregistré'), findsOneWidget);

    final net = (await tester.runAsync(() => c.read(pipeNetworksRepositoryProvider).watchBySite('demo-site').first))!.single;
    expect(net.routeCoordinates, hasLength(3));
    expect(net.knownDepthMeters, 0.8);
    expect(net.depthReference, 'Plan P-104 rév. C');
    expect(net.verificationStatus, VerificationStatus.suspected, reason: 'status left at default');
    expect(net.startLabel, isNull);

    // Select the second run on the map and prove it on site.
    await tester.tapAt(center + const Offset(40, -10));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('map.panel')), findsOneWidget);
    expect(find.text('Tronçon 2'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('map.segment.edit')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('map.segment.edit')));
    await tester.pumpAndSettle();
    await pick(tester, const Key('evidence.source'), 'Vérification terrain');
    await pick(tester, const ValueKey('evidence.status.fieldVerification'), 'Vérifié physiquement');
    await tester.enterText(find.byKey(const Key('evidence.depth')), '0.65');
    await tester.enterText(find.byKey(const Key('evidence.depthRef')), 'Fouille F-07');
    await tester.tap(find.byKey(const Key('segment.save')));
    await tester.pumpAndSettle();
    expect(find.text('Preuve du tronçon enregistrée'), findsOneWidget);
    final segs = (await tester.runAsync(() => c.read(pipeSegmentsRepositoryProvider).watchBySite('demo-site').first))!;
    expect(segs.single.verificationStatus, VerificationStatus.physicallyVerified);
    expect(segs.single.knownDepthMeters, 0.65);
    final ev = NetworkService.evidence(net, segs);
    expect(ev.map((e) => e.status), [VerificationStatus.suspected, VerificationStatus.physicallyVerified]);

    // Networks list with status filter.
    await tester.tap(find.byKey(const Key('map.list')));
    await tester.pumpAndSettle();
    expect(find.byType(NetworksListScreen), findsOneWidget);
    expect(find.textContaining('PEHD · Ø 63 mm'), findsOneWidget);
    await tester.tap(find.byKey(const Key('networks.status.physicallyVerified')));
    await tester.pumpAndSettle();
    expect(find.text('Aucun réseau'), findsOneWidget);
  });

  testWidgets('inspectors only record hypotheses; no documentation tools', (tester) async {
    await pumpApp(tester, prefs: {'auth.demoSessionEmail': 'inspecteur@demo.local'}, extraOverrides: overrides);
    containerOf(tester).read(routerProvider).go(AppRoutes.map);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('map.add')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('map.add.reference')), findsNothing, reason: 'no reference / drawing import');
    expect(find.byKey(const Key('map.add.drawing')), findsNothing);
    expect(find.byKey(const Key('map.add.zone')), findsNothing);
    await tester.tap(find.byKey(const Key('map.add.network')));
    await tester.pumpAndSettle();
    expect(find.textContaining('vous enregistrez des hypothèses'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('evidence.status.visualObservation')));
    await tester.pumpAndSettle();
    expect(find.text('Documenté').hitTestable(), findsNothing);
    expect(find.text('Vérifié physiquement').hitTestable(), findsNothing);
    expect(find.text('Rejeté').hitTestable(), findsOneWidget);
  });

  testWidgets('GPS mode explains that Google Maps needs a project key', (tester) async {
    await pumpApp(tester, prefs: {'auth.demoSessionEmail': 'hse@demo.local'}, extraOverrides: overrides);
    containerOf(tester).read(routerProvider).go(AppRoutes.map);
    await tester.pumpAndSettle();
    await tester.tap(find.text('GPS (extérieur)'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('map.gpsUnavailable')), findsOneWidget);
    expect(find.textContaining('Le mode local reste disponible'), findsOneWidget);
  });

  testWidgets('drawing calibration from two known points', (tester) async {
    await pumpApp(tester, prefs: {'auth.demoSessionEmail': 'hse@demo.local'}, extraOverrides: overrides);
    final c = containerOf(tester);
    final png = Uint8List.fromList(img.encodePng(img.Image(width: 400, height: 300)));
    final d = (await tester.runAsync(() => c.read(networkServiceProvider).importDrawing(
        siteId: 'demo-site', bytes: png, contentType: 'image/png', name: 'Plan RDC', drawingNumber: 'P-104')))!;
    await tester.runAsync(() => c.read(drawingImageProvider(d.storagePath).future));

    c.read(routerProvider).go(AppRoutes.map);
    await tester.pumpAndSettle();
    expect(find.textContaining('non calé'), findsOneWidget);
    await tester.tap(find.text('Caler'));
    await tester.pumpAndSettle();

    final canvas = find.byKey(const Key('calib.canvas'));
    final r = tester.getRect(canvas);
    Future<void> point(Offset at, String x, String y) async {
      await tester.tapAt(at);
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('calib.x')), x);
      await tester.enterText(find.byKey(const Key('calib.y')), y);
      await tester.tap(find.byKey(const Key('calib.ok')));
      await tester.pumpAndSettle();
    }
    // Left-bottom corner = (0,0); right-bottom corner = (20,0): 400 px over 20 m.
    await point(r.bottomLeft + const Offset(1, -1), '0', '0');
    await point(r.bottomRight + const Offset(-1, -1), '20', '0');
    expect(find.byKey(const Key('calib.result')), findsOneWidget);
    expect(find.textContaining('20.'), findsWidgets, reason: '≈ 20 px per metre');
    await tester.tap(find.byKey(const Key('calib.save')));
    await tester.pumpAndSettle();
    expect(find.text('Calage enregistré'), findsOneWidget);
    final saved = (await tester.runAsync(() => c.read(siteDrawingsRepositoryProvider).getById(d.meta.id)))!;
    expect(saved.isCalibrated, isTrue);
    expect(find.textContaining('non calé'), findsNothing);
  });

  testWidgets('map with references and a route renders in Arabic on a small phone', (tester) async {
    await pumpApp(tester,
        size: const Size(360, 800),
        prefs: {'auth.demoSessionEmail': 'hse@demo.local', 'settings.language': 'ar'},
        extraOverrides: overrides);
    final c = containerOf(tester);
    await tester.runAsync(() => c.read(networkServiceProvider).addReference('demo-site', 'C4', const RoutePoint(4, 3)));
    final n = (await tester.runAsync(() => c.read(networkServiceProvider).create(const PipeNetwork(
          meta: RecordMeta.draft('demo-site'),
          pipeId: 'EF-01',
          material: PipeMaterial.ppr,
          sourceType: SourceType.visualObservation,
          verificationStatus: VerificationStatus.suspected,
        ))))!;
    await tester.runAsync(() => c.read(networkServiceProvider).saveRoute(n, const [RoutePoint(0, 0), RoutePoint(8, 2)]));
    c.read(routerProvider).go(AppRoutes.map);
    await tester.pumpAndSettle();
    expect(find.text('خريطة الشبكة'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('reference point added by tapping the map', (tester) async {
    await pumpApp(tester, prefs: {'auth.demoSessionEmail': 'maintenance@demo.local'}, extraOverrides: overrides);
    final c = containerOf(tester);
    c.read(routerProvider).go(AppRoutes.map);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('map.add')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('map.add.reference')));
    await tester.pumpAndSettle();
    expect(find.textContaining("Touchez l'emplacement du point de référence"), findsOneWidget);
    await tester.tapAt(tester.getCenter(find.byKey(const Key('map.canvas'))) + const Offset(30, -60));
    await tester.pumpAndSettle();
    // Keyboard flow: "next" moves to the comment field, "done" submits.
    await tester.enterText(find.byKey(const Key('ref.name')), 'Poteau C4');
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pumpAndSettle();
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.text('Point de référence enregistré'), findsOneWidget);
    final refs = (await tester.runAsync(() => c.read(mapReferencesRepositoryProvider).watchBySite('demo-site').first))!;
    expect(refs.single.name, 'Poteau C4');
    expect(refs.single.point.y, greaterThan(0));
  });
}
