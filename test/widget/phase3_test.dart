import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:underground_scan_ai/app/routes.dart';
import 'package:underground_scan_ai/core/backend/repository_providers.dart';
import 'package:underground_scan_ai/core/services/location_service.dart';
import 'package:underground_scan_ai/features/history/presentation/history_screen.dart';
import 'package:underground_scan_ai/features/scanner/application/scan_providers.dart';
import 'package:underground_scan_ai/features/scanner/presentation/annotation_editor_screen.dart';
import 'package:underground_scan_ai/features/scanner/presentation/capture_screen.dart';
import 'package:underground_scan_ai/features/scanner/presentation/media_viewer_screen.dart';
import 'package:underground_scan_ai/features/scanner/presentation/session_detail_screen.dart';
import 'package:underground_scan_ai/features/sites/presentation/site_form_screen.dart';
import 'package:underground_scan_ai/features/sites/presentation/sites_screen.dart';
import 'package:underground_scan_ai/models/annotation.dart';
import 'package:underground_scan_ai/models/scan_image.dart';

import '../data/phase3_logic_test.dart' show FakeLocation;
import '../helpers.dart';

final overrides = [
  cameraDescriptionsProvider.overrideWith((ref) async => const []),
  locationServiceProvider.overrideWithValue(FakeLocation(const LocationFix.failed(LocationFailure.timeout))),
];

ProviderContainer containerOf(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));

Future<Uint8List> makePng(WidgetTester tester) async => (await tester.runAsync(() async {
      final rec = ui.PictureRecorder();
      Canvas(rec).drawRect(const Rect.fromLTWH(0, 0, 40, 30), Paint()..color = const Color(0xFF888888));
      final img = await rec.endRecording().toImage(40, 30);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      return data!.buffer.asUint8List();
    }))!;

void main() {
  testWidgets('full scan flow in demo mode', (tester) async {
    await pumpApp(tester, prefs: {'auth.demoSessionEmail': 'inspecteur@demo.local'}, extraOverrides: overrides);

    // The sandbox site is auto-selected (only site).
    expect(find.text('Site DÉMO – Usine (local)'), findsOneWidget);

    // Scanner → new session sheet → start.
    await tester.tap(find.byKey(const Key('module.scanner')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('session.area')), 'Entrepôt B, travée 3');
    await tester.tap(find.byKey(const Key('session.start')));
    await tester.pumpAndSettle();

    // No GPS: stated, not invented. Capture screen honest about missing camera.
    expect(find.textContaining('Session créée sans position'), findsOneWidget);
    expect(find.byType(CaptureScreen), findsOneWidget);
    expect(find.text('Aucune caméra disponible sur cet appareil.'), findsOneWidget);
    expect(find.textContaining('ne détecte pas les canalisations'), findsOneWidget);
    await tester.tap(find.byKey(const Key('capture.finish')));
    await tester.pumpAndSettle();

    // Add a photo through the real media service (camera hardware is not available in tests).
    final c = containerOf(tester);
    final png = await makePng(tester);
    final session = (await tester.runAsync(
        () => c.read(scanSessionsRepositoryProvider).watchBySite('demo-site').first))!.single;
    await tester.runAsync(() => c.read(mediaServiceProvider).addToSession(
          siteId: 'demo-site', sessionId: session.meta.id, bytes: png,
          contentType: 'image/png', capturedAt: DateTime(2026, 11, 28, 10)));

    // History lists the session with its media count; filters work.
    c.read(routerProvider).go(AppRoutes.history);
    await tester.pumpAndSettle();
    expect(find.byType(HistoryScreen), findsOneWidget);
    expect(find.text(session.reference), findsOneWidget);
    expect(find.text('1 média'), findsOneWidget);
    await tester.tap(find.byKey(const Key('history.status.closed')));
    await tester.pumpAndSettle();
    expect(find.text('Aucune session ne correspond aux filtres.'), findsOneWidget);
    await tester.tap(find.byKey(const Key('history.status.all')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('history.search')), 'travée 3');
    await tester.pumpAndSettle();
    expect(find.text(session.reference), findsOneWidget);

    // Detail.
    await tester.tap(find.byKey(Key('history.session.${session.meta.id}')));
    await tester.pumpAndSettle();
    expect(find.byType(SessionDetailScreen), findsOneWidget);
    expect(find.text('Non disponible'), findsOneWidget, reason: 'no position');
    expect(find.text('Inspecteur Démo'), findsOneWidget);

    // Viewer shows provenance and hash.
    final image = (await tester.runAsync(
        () => c.read(scanImagesRepositoryProvider).watchBySite('demo-site').first))!.single;
    await tester.runAsync(() => c.read(mediaBytesProvider(image.storagePath).future));
    await tester.runAsync(() => c.read(imageSizeProvider(image.storagePath).future));
    await tester.tap(find.byKey(Key('media.${image.meta.id}')));
    await tester.pumpAndSettle();
    expect(find.byType(MediaViewerScreen), findsOneWidget);
    expect(find.textContaining(image.sha256), findsOneWidget);
    expect(find.textContaining('Caméra de l\'application'), findsOneWidget);
    expect(find.textContaining('Aucune annotation'), findsOneWidget);

    // Annotate: draw an arrow, save, back in viewer it is counted.
    await tester.tap(find.byKey(const Key('media.annotate')));
    await tester.pumpAndSettle();
    expect(find.byType(AnnotationEditorScreen), findsOneWidget);
    await tester.tap(find.byTooltip('Flèche'));
    await tester.pump();
    final canvas = find.byKey(const Key('annotation.canvas'));
    await tester.drag(canvas, const Offset(80, 40));
    await tester.pump();
    await tester.tap(find.byKey(const Key('annotation.save')));
    await tester.pumpAndSettle();
    expect(find.text('Annotations enregistrées'), findsOneWidget);
    final saved = (await tester.runAsync(
        () => c.read(scanImagesRepositoryProvider).getById(image.meta.id)))!;
    expect(saved.annotations.single.kind, AnnotationKind.arrow);
    expect(saved.sha256, image.sha256, reason: 'original file untouched');
    expect(find.textContaining('1 annotation'), findsOneWidget);

    // Back to detail, close the session.
    await goBack(tester);
    await tester.tap(find.byKey(const Key('session.close')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('session.confirmClose')));
    await tester.pumpAndSettle();
    expect(find.text('Clôturée'), findsOneWidget);
    expect(find.byKey(const Key('session.resume')), findsNothing);
  });

  testWidgets('unsaved annotations ask before being discarded', (tester) async {
    await pumpApp(tester, prefs: {'auth.demoSessionEmail': 'hse@demo.local'}, extraOverrides: overrides);
    final c = containerOf(tester);
    final png = await makePng(tester);
    final img = (await tester.runAsync(() => c.read(mediaServiceProvider).addToSession(
          siteId: 'demo-site', sessionId: 'sess-x', bytes: png,
          contentType: 'image/png', capturedAt: DateTime(2026))))!;
    await tester.runAsync(() => c.read(imageSizeProvider(img.storagePath).future));
    c.read(routerProvider).go(AppRoutes.annotate('demo-site', 'sess-x', img.meta.id));
    await tester.pumpAndSettle();
    await tester.drag(find.byKey(const Key('annotation.canvas')), const Offset(60, 20));
    await tester.pump();
    await goBack(tester);
    expect(find.text('Abandonner les modifications non enregistrées ?'), findsOneWidget);
    await tester.tap(find.text('Abandonner'));
    await tester.pumpAndSettle();
    final stored = (await tester.runAsync(() => c.read(scanImagesRepositoryProvider).getById(img.meta.id)))!;
    expect(stored.annotations, isEmpty);
    expect(stored.captureSource, CaptureSource.camera);
  });

  testWidgets('administrator creates a site, which becomes active', (tester) async {
    await pumpApp(tester, prefs: {'auth.demoSessionEmail': 'admin@demo.local'}, extraOverrides: overrides);
    await tester.tap(find.byKey(const Key('dashboard.site')));
    await tester.pumpAndSettle();
    expect(find.byType(SitesScreen), findsOneWidget);
    expect(find.textContaining('les données restent en mémoire'), findsOneWidget);
    await tester.tap(find.byKey(const Key('sites.new')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('site.save')));
    await tester.pumpAndSettle();
    expect(find.text('Champ obligatoire'), findsNWidgets(2));
    await tester.enterText(find.byKey(const Key('site.name')), 'Usine Nord');
    await tester.enterText(find.byKey(const Key('site.company')), 'ACME Industrie');
    await tester.tap(find.byKey(const Key('site.save')));
    await tester.pumpAndSettle();
    expect(find.byType(SitesScreen), findsOneWidget);
    await goBack(tester);
    expect(find.text('Usine Nord'), findsOneWidget, reason: 'new site is active on the dashboard');
  });

  testWidgets('non-administrators cannot create sites', (tester) async {
    await pumpApp(tester, prefs: {'auth.demoSessionEmail': 'maintenance@demo.local'}, extraOverrides: overrides);
    await tester.tap(find.byKey(const Key('dashboard.site')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('sites.new')), findsNothing);
    containerOf(tester).read(routerProvider).go(AppRoutes.newSite);
    await tester.pumpAndSettle();
    expect(find.byType(SiteFormScreen), findsNothing);
    expect(find.byType(SitesScreen), findsOneWidget);
  });

  testWidgets('history renders in Arabic on a small phone without overflow', (tester) async {
    await pumpApp(tester,
        size: const Size(360, 800),
        prefs: {'auth.demoSessionEmail': 'hse@demo.local', 'settings.language': 'ar'},
        extraOverrides: overrides);
    containerOf(tester).read(routerProvider).go(AppRoutes.history);
    await tester.pumpAndSettle();
    expect(find.text('سجل عمليات المسح'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
