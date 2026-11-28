import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:underground_scan_ai/app/routes.dart';
import 'package:underground_scan_ai/core/backend/repository_providers.dart';
import 'package:underground_scan_ai/core/vision/surface_cv_analyzer.dart';
import 'package:underground_scan_ai/core/vision/visual_analyzer.dart';
import 'package:underground_scan_ai/features/ai_analysis/application/analysis_service.dart';
import 'package:underground_scan_ai/features/ai_analysis/presentation/ai_analysis_screen.dart';
import 'package:underground_scan_ai/features/scanner/presentation/media_viewer_screen.dart';
import 'package:underground_scan_ai/models/ai_observation.dart';
import 'package:underground_scan_ai/models/scan_image.dart';

import '../helpers.dart';
import '../vision/surface_cv_analyzer_test.dart' show concrete;
import 'phase3_test.dart' show overrides, containerOf;

/// Runs the analyzer synchronously (compute() needs real isolates).
class SyncAnalyzer implements VisualAnalyzer {
  const SyncAnalyzer();
  @override
  AnalyzerInfo get info => const SurfaceCvAnalyzer().info;
  @override
  Future<AnalysisOutcome> analyze(Uint8List b) async => SurfaceCvAnalyzer.analyzeEncoded(b);
}

final p4overrides = [...overrides, visualAnalyzerProvider.overrideWithValue(const SyncAnalyzer())];

Future<ScanImage> addPhoto(WidgetTester tester, ProviderContainer c, img.Image im) async {
  final bytes = Uint8List.fromList(img.encodePng(im));
  final image = (await tester.runAsync(() => c.read(mediaServiceProvider).addToSession(
        siteId: 'demo-site', sessionId: 'sess-1', bytes: bytes,
        contentType: 'image/png', capturedAt: DateTime(2026, 11, 28, 10))))!;
  await tester.runAsync(() => c.read(imageSizeProvider(image.storagePath).future));
  return image;
}

void main() {
  testWidgets('analyse a photo, keep hypotheses, review them in the module', (tester) async {
    await pumpApp(tester, prefs: {'auth.demoSessionEmail': 'hse@demo.local'}, extraOverrides: p4overrides);
    final c = containerOf(tester);
    final im = concrete();
    img.fillRect(im, x1: 60, y1: 140, x2: 340, y2: 156, color: img.ColorRgb8(235, 200, 30));
    final photo = await addPhoto(tester, c, im);

    c.read(routerProvider).go(AppRoutes.analysis('demo-site', 'sess-1', photo.meta.id));
    await tester.pumpAndSettle();
    expect(find.textContaining('ne confirment pas la présence'), findsOneWidget);
    expect(find.textContaining('scores heuristiques non calibrés'), findsOneWidget);

    await tester.runAsync(() async {
      await tester.tap(find.byKey(const Key('analysis.run')));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    expect(find.text('Résultats de l\'analyse (non enregistrés)'), findsOneWidget);
    expect(find.textContaining('Marquage peint au sol (jaune)'), findsOneWidget);
    expect(find.textContaining('Score'), findsWidgets);

    await tester.tap(find.byKey(const Key('analysis.save')));
    await tester.pumpAndSettle();
    expect(find.text('Hypothèses enregistrées (statut : suspecté)'), findsOneWidget);
    expect(find.textContaining('déjà été analysée'), findsOneWidget);
    final runButton = tester.widget<FilledButton>(find.byKey(const Key('analysis.run')));
    expect(runButton.onPressed, isNull, reason: 'no duplicate analysis for the same version');

    // Module list: recommended action, GPS (none in demo), review by HSE.
    c.read(routerProvider).go(AppRoutes.ai);
    await tester.pumpAndSettle();
    expect(find.byType(AiAnalysisScreen), findsOneWidget);
    expect(find.textContaining('Identifier la signification du marquage'), findsOneWidget);
    final saved = (await tester.runAsync(() => c.read(aiObservationsRepositoryProvider).watchBySite('demo-site').first))!;
    final id = saved.single.meta.id;
    await tester.tap(find.byKey(Key('obs.dismiss.$id')));
    await tester.pumpAndSettle();
    expect(find.byKey(Key('obs.$id')), findsNothing, reason: 'filtered out of "à examiner"');
    await tester.tap(find.byKey(const Key('ai.review.dismissed')));
    await tester.pumpAndSettle();
    expect(find.byKey(Key('obs.$id')), findsOneWidget);
    final stored = (await tester.runAsync(() => c.read(aiObservationsRepositoryProvider).getById(id)))!;
    expect(stored.reviewStatus, ReviewStatus.dismissed);
    expect(stored.toFields()['verification_status'], 'rejected');
  });

  testWidgets('plain concrete: told that no finding is not absence of network', (tester) async {
    await pumpApp(tester, prefs: {'auth.demoSessionEmail': 'inspecteur@demo.local'}, extraOverrides: p4overrides);
    final c = containerOf(tester);
    final photo = await addPhoto(tester, c, concrete());
    c.read(routerProvider).go(AppRoutes.analysis('demo-site', 'sess-1', photo.meta.id));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const Key('analysis.run')));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('analysis.none')), findsOneWidget);
    expect(find.textContaining('ne signifie pas l\'absence de réseau'), findsOneWidget);
  });

  testWidgets('manual observation by drawing a box; inspectors cannot review', (tester) async {
    await pumpApp(tester, prefs: {'auth.demoSessionEmail': 'inspecteur@demo.local'}, extraOverrides: p4overrides);
    final c = containerOf(tester);
    final photo = await addPhoto(tester, c, concrete());
    c.read(routerProvider).go(AppRoutes.analysis('demo-site', 'sess-1', photo.meta.id));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('analysis.manual')));
    await tester.pump();
    expect(find.text('Tracez un rectangle autour de l\'indice visible.'), findsOneWidget);
    await tester.drag(find.byKey(const Key('analysis.canvas')), const Offset(120, 80));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('manual.indicator')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reprise de béton').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('manual.save')));
    await tester.pumpAndSettle();
    expect(find.text('Observation enregistrée'), findsOneWidget);
    final list = (await tester.runAsync(() => c.read(aiObservationsRepositoryProvider).watchBySite('demo-site').first))!;
    final o = list.single;
    expect(o.origin, ObservationOrigin.manual);
    expect(o.indicator, VisualIndicator.concreteRepair);
    expect(o.confidence, isNull);
    expect(o.box.isValid, isTrue);
    expect(find.text('Observation manuelle'), findsOneWidget);
    expect(find.byKey(Key('obs.confirm.${o.meta.id}')), findsNothing, reason: 'inspectors cannot review');
  });

  testWidgets('photo viewer offers analysis; module is enabled on the dashboard', (tester) async {
    await pumpApp(tester, prefs: {'auth.demoSessionEmail': 'inspecteur@demo.local'}, extraOverrides: p4overrides);
    final c = containerOf(tester);
    final photo = await addPhoto(tester, c, concrete());
    c.read(routerProvider).go(AppRoutes.media('demo-site', 'sess-1', photo.meta.id));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('media.analyze')), findsOneWidget);
    c.read(routerProvider).go(AppRoutes.dashboard);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('module.ai')));
    await tester.pumpAndSettle();
    expect(find.byType(AiAnalysisScreen), findsOneWidget);
    expect(find.text('Aucune observation'), findsOneWidget);
  });
}
