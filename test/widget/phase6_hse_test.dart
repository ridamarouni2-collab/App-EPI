import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:underground_scan_ai/app/routes.dart';
import 'package:underground_scan_ai/core/backend/repository_providers.dart';
import 'package:underground_scan_ai/features/hse_risk/application/hse_service.dart';
import 'package:underground_scan_ai/features/hse_risk/presentation/hse_screen.dart';
import 'package:underground_scan_ai/features/hse_risk/presentation/zone_detail_screen.dart';
import 'package:underground_scan_ai/features/network_map/application/network_service.dart';
import 'package:underground_scan_ai/models/corrective_action.dart';
import 'package:underground_scan_ai/models/geo.dart';
import 'package:underground_scan_ai/models/pipe_enums.dart';
import 'package:underground_scan_ai/models/pipe_network.dart';
import 'package:underground_scan_ai/models/record_meta.dart';
import 'package:underground_scan_ai/models/risk_zone.dart';
import 'package:underground_scan_ai/models/verification_status.dart';

import '../helpers.dart';
import 'phase3_test.dart' show overrides, containerOf;

Future<PipeNetwork> seedNetwork(WidgetTester tester) async {
  final c = containerOf(tester);
  final n = (await tester.runAsync(() => c.read(networkServiceProvider).create(const PipeNetwork(
        meta: RecordMeta.draft('demo-site'),
        pipeId: 'EF-01',
        material: PipeMaterial.pehd,
        sourceType: SourceType.visualObservation,
        verificationStatus: VerificationStatus.suspected,
      ))))!;
  return (await tester.runAsync(() => c.read(networkServiceProvider).saveRoute(n, const [RoutePoint(-6, 0), RoutePoint(6, 0)])))!;
}

void main() {
  testWidgets('HSE creates a no-drill corridor from a network; drilling check warns on it', (tester) async {
    await pumpApp(tester, prefs: {'auth.demoSessionEmail': 'hse@demo.local'}, extraOverrides: overrides);
    final c = containerOf(tester);
    await seedNetwork(tester);
    c.read(routerProvider).go(AppRoutes.map);
    await tester.pumpAndSettle();

    // Select the route, create the corridor.
    final center = tester.getCenter(find.byKey(const Key('map.canvas')));
    await tester.tapAt(center);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('map.corridor')));
    await tester.tap(find.byKey(const Key('map.corridor')));
    await tester.pumpAndSettle();
    expect(find.text('NP-EF-01'), findsOneWidget, reason: 'default code');
    await tester.enterText(find.byKey(const Key('zone.buffer')), '25');
    await tester.tap(find.byKey(const Key('zone.save')));
    await tester.pumpAndSettle();
    expect(find.text('Largeur invalide (0 à 20 m).'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('zone.buffer')), '1.5');
    await tester.tap(find.byKey(const Key('zone.save')));
    await tester.pumpAndSettle();
    expect(find.text('Zone NP-EF-01 créée'), findsOneWidget);
    final zones = (await tester.runAsync(() => c.read(riskZonesRepositoryProvider).watchBySite('demo-site').first))!;
    expect(zones.single.bufferMeters, 1.5);

    // Drilling check right on the route → warning with the zone.
    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('map.add')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('map.add.drill')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('map.drillBanner')), findsOneWidget);
    await tester.tapAt(center);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('drill.result')), findsOneWidget);
    expect(find.textContaining('Ne pas percer avant vérification'), findsOneWidget);
    expect(find.textContaining('NP-EF-01'), findsWidgets);
    expect(find.textContaining('EF-01 à 0.0 m'), findsOneWidget);
  });

  testWidgets('drilling check far from anything never says "safe"', (tester) async {
    await pumpApp(tester, prefs: {'auth.demoSessionEmail': 'inspecteur@demo.local'}, extraOverrides: overrides);
    final c = containerOf(tester);
    await seedNetwork(tester);
    c.read(routerProvider).go(AppRoutes.drillCheck);
    await tester.pumpAndSettle();
    await tester.tapAt(tester.getCenter(find.byKey(const Key('map.canvas'))) + const Offset(0, -200));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('drill.clear')), findsOneWidget);
    expect(find.textContaining('ne garantit pas l\'absence de réseau'), findsOneWidget);
    expect(find.textContaining('autorisation de perçage restent obligatoires'), findsOneWidget);
  });

  testWidgets('HSE draws a polygon zone, adds an action and a comment; tech completes it; HSE validates', (tester) async {
    await pumpApp(tester, prefs: {'auth.demoSessionEmail': 'hse@demo.local'}, extraOverrides: overrides);
    final c = containerOf(tester);
    c.read(routerProvider).go(AppRoutes.hse);
    await tester.pumpAndSettle();
    expect(find.byType(HseScreen), findsOneWidget);
    expect(find.textContaining('Ne pas percer avant vérification'), findsOneWidget);
    await tester.tap(find.byKey(const Key('hse.newZone')));
    await tester.pumpAndSettle();
    final center = tester.getCenter(find.byKey(const Key('map.canvas')));
    for (final d in [const Offset(-60, -40), const Offset(60, -40), const Offset(60, 40)]) {
      await tester.tapAt(center + d);
      await tester.pump();
    }
    expect(find.text('3 points'), findsOneWidget);
    await tester.tap(find.byKey(const Key('zone.finish')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('zone.code')), 'RZ-07');
    await tester.enterText(find.byKey(const Key('zone.name')), 'Atelier soudure');
    await tester.tap(find.byKey(const Key('zone.save')));
    await tester.pumpAndSettle();
    expect(find.text('Zone RZ-07 créée'), findsOneWidget);

    final z = (await tester.runAsync(() => c.read(riskZonesRepositoryProvider).watchBySite('demo-site').first))!.single;
    c.read(routerProvider).go(AppRoutes.zone('demo-site', z.meta.id));
    await tester.pumpAndSettle();
    expect(find.byType(ZoneDetailScreen), findsOneWidget);
    await tester.enterText(find.byKey(const Key('zone.comment')), 'Zone balisée');
    await tester.tap(find.byKey(const Key('zone.comment.send')));
    await tester.pumpAndSettle();
    expect(find.text('Zone balisée'), findsOneWidget);

    await tester.tap(find.byKey(const Key('zone.newAction')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('action.title')), 'Marquer le sol');
    await tester.enterText(find.byKey(const Key('action.responsible')), 'Équipe maintenance');
    await tester.tap(find.byKey(const Key('action.save')));
    await tester.pumpAndSettle();
    expect(find.text('Marquer le sol'), findsOneWidget);
    final a = (await tester.runAsync(() => c.read(correctiveActionsRepositoryProvider).watchBySite('demo-site').first))!.single;
    expect(a.riskZoneId, z.meta.id);

    await tester.tap(find.byKey(Key('action.done.${a.meta.id}')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key('action.validate.${a.meta.id}')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('action.validate.ok')));
    await tester.pumpAndSettle();
    final v = (await tester.runAsync(() => c.read(correctiveActionsRepositoryProvider).getById(a.meta.id)))!;
    expect(v.status, ActionStatus.validated);
    expect(v.validatedBy, 'demo-hse');
  });

  testWidgets('non-HSE roles cannot create zones nor validate; overdue actions are flagged', (tester) async {
    await pumpApp(tester, prefs: {'auth.demoSessionEmail': 'maintenance@demo.local'}, extraOverrides: overrides);
    final c = containerOf(tester);
    // Seed as the in-memory repository allows (rules enforce roles server-side).
    await tester.runAsync(() => c.read(hseServiceProvider).createAction(
        siteId: 'demo-site', title: 'Ancienne action', responsibleName: 'X', deadline: DateTime(2020, 1, 1)));
    c.read(routerProvider).go(AppRoutes.hse);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('hse.newZone')), findsNothing);
    await tester.tap(find.byKey(const Key('hse.tab.actions')));
    await tester.pumpAndSettle();
    expect(find.text('En retard'), findsWidgets);
    expect(find.textContaining('Valider'), findsNothing);
  });

  testWidgets('dashboard HSE module is enabled and counts open zones', (tester) async {
    await pumpApp(tester, prefs: {'auth.demoSessionEmail': 'hse@demo.local'}, extraOverrides: overrides);
    final c = containerOf(tester);
    await tester.runAsync(() => c.read(hseServiceProvider).createPolygonZone(siteId: 'demo-site', code: 'RZ-1', name: 'n',
        type: RiskZoneType.drillingProhibited, level: RiskLevel.high,
        polygon: const [RoutePoint(0, 0), RoutePoint(2, 0), RoutePoint(2, 2)]));
    c.read(routerProvider).go(AppRoutes.dashboard);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('module.hse')));
    await tester.pumpAndSettle();
    expect(find.byType(HseScreen), findsOneWidget);
    expect(find.textContaining('RZ-1'), findsOneWidget);
  });
}
