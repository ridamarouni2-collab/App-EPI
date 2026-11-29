import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:underground_scan_ai/app/routes.dart';
import 'package:underground_scan_ai/core/backend/repository_providers.dart';
import 'package:underground_scan_ai/core/widgets/configuration_error_app.dart';
import 'package:underground_scan_ai/features/hse_risk/application/hse_service.dart';
import 'package:underground_scan_ai/features/network_map/application/network_service.dart';
import 'package:underground_scan_ai/features/reports/application/report_service.dart';
import 'package:underground_scan_ai/features/reports/presentation/reports_screen.dart';
import 'package:underground_scan_ai/features/scanner/application/capture_queue.dart';
import 'package:underground_scan_ai/features/scanner/application/scan_session_service.dart';
import 'package:underground_scan_ai/models/scan_image.dart';
import 'package:underground_scan_ai/repositories/pending_capture_store.dart';
import 'package:underground_scan_ai/models/geo.dart';
import 'package:underground_scan_ai/models/pipe_enums.dart';
import 'package:underground_scan_ai/models/pipe_network.dart';
import 'package:underground_scan_ai/models/record_meta.dart';
import 'package:underground_scan_ai/models/risk_zone.dart';
import 'package:underground_scan_ai/models/verification_status.dart';
import 'package:underground_scan_ai/repositories/media_storage_repository.dart';

import '../helpers.dart';
import 'phase3_test.dart' show overrides, containerOf;

void main() {
  testWidgets('generates, stores, lists and re-opens a PDF report', (
    tester,
  ) async {
    final shared = <(Uint8List, String)>[];
    await pumpApp(
      tester,
      prefs: {'auth.demoSessionEmail': 'hse@demo.local'},
      extraOverrides: [
        ...overrides,
        pdfSharerProvider.overrideWithValue((b, n) async => shared.add((b, n))),
      ],
    );
    final c = containerOf(tester);
    await tester.runAsync(() async {
      final (session, _) = await c
          .read(scanSessionServiceProvider)
          .start(siteId: 'demo-site', areaDescription: 'Atelier A');
      final photo = img.Image(width: 320, height: 240);
      img.fill(photo, color: img.ColorRgb8(140, 140, 140));
      await c
          .read(mediaServiceProvider)
          .addToSession(
            siteId: 'demo-site',
            sessionId: session.meta.id,
            bytes: Uint8List.fromList(img.encodeJpg(photo)),
            contentType: 'image/jpeg',
            capturedAt: DateTime.now(),
          );
      final n = await c
          .read(networkServiceProvider)
          .create(
            const PipeNetwork(
              meta: RecordMeta.draft('demo-site'),
              pipeId: 'EF-01',
              material: PipeMaterial.ppr,
              sourceType: SourceType.visualObservation,
              verificationStatus: VerificationStatus.suspected,
            ),
          );
      await c.read(networkServiceProvider).saveRoute(n, const [
        RoutePoint(0, 0),
        RoutePoint(6, 0),
      ]);
      await c
          .read(hseServiceProvider)
          .createPolygonZone(
            siteId: 'demo-site',
            code: 'RZ-1',
            name: 'Zone',
            type: RiskZoneType.drillingProhibited,
            level: RiskLevel.high,
            polygon: const [
              RoutePoint(0, 0),
              RoutePoint(3, 0),
              RoutePoint(3, 3),
            ],
          );
    });

    await tester.tap(find.byKey(const Key('module.reports')));
    await tester.pumpAndSettle();
    expect(find.byType(ReportsScreen), findsOneWidget);
    expect(find.text('Aucun rapport'), findsOneWidget);
    await tester.tap(find.byKey(const Key('reports.new')));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const Key('report.generate')));
      for (var i = 0; i < 60 && shared.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 200));
        await tester.pump();
      }
    });
    await tester.pumpAndSettle();

    expect(shared, hasLength(1), reason: 'share sheet opened with the new PDF');
    final (bytes, name) = shared.single;
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    expect(name, startsWith('RPT-'));

    final reports = (await tester.runAsync(
      () => c.read(reportsRepositoryProvider).watchBySite('demo-site').first,
    ))!;
    final r = reports.single;
    expect(
      r.sha256,
      sha256Hex(bytes),
      reason: 'stored fingerprint matches the PDF',
    );
    expect(
      r.storagePath,
      'sites/demo-site/reports/${r.storagePath.split('/').last}',
    );
    expect(r.authorName, 'Responsable HSE Démo');
    final inspection = (await tester.runAsync(
      () => c.read(inspectionsRepositoryProvider).getById(r.inspectionId),
    ))!;
    expect(inspection.scanSessionIds, hasLength(1));

    expect(find.byKey(Key('report.${r.meta.id}')), findsOneWidget);
    await tester.runAsync(() async {
      await tester.tap(find.byKey(Key('report.open.${r.meta.id}')));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pump();
    expect(shared, hasLength(2));
    expect(
      shared.last.$1,
      bytes,
      reason: 're-opened from storage, identical bytes',
    );
  });

  testWidgets('reports module is enabled; every module is now live', (
    tester,
  ) async {
    await pumpApp(
      tester,
      prefs: {'auth.demoSessionEmail': 'inspecteur@demo.local'},
      extraOverrides: overrides,
    );
    containerOf(tester).read(routerProvider).go(AppRoutes.reports);
    await tester.pumpAndSettle();
    expect(find.byType(ReportsScreen), findsOneWidget);
  });

  testWidgets('dashboard shows waiting uploads and sends them', (tester) async {
    final store = InMemoryPendingCaptureStore();
    final photo = img.Image(width: 64, height: 48);
    await store.save(
      PendingCapture(
        id: 'cap-old',
        siteId: 'demo-site',
        sessionId: 'sess-1',
        contentType: 'image/jpeg',
        capturedAt: DateTime(2026, 11, 27, 16),
        source: CaptureSource.camera,
      ),
      Uint8List.fromList(img.encodeJpg(photo)),
    );
    await pumpApp(
      tester,
      prefs: {'auth.demoSessionEmail': 'inspecteur@demo.local'},
      extraOverrides: [
        ...overrides,
        pendingCaptureStoreProvider.overrideWithValue(store),
      ],
    );
    expect(find.byKey(const Key('dashboard.pending')), findsOneWidget);
    expect(
      find.textContaining("1 média capturé n'a pas encore été envoyé"),
      findsOneWidget,
    );
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const Key('dashboard.pending.send')));
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pumpAndSettle();
    expect(find.text('1 média envoyé'), findsOneWidget);
    expect(find.byKey(const Key('dashboard.pending')), findsNothing);
    final c = containerOf(tester);
    final images = (await tester.runAsync(
      () => c.read(scanImagesRepositoryProvider).watchBySite('demo-site').first,
    ))!;
    expect(images.single.capturedAt, DateTime(2026, 11, 27, 16));
  });

  testWidgets(
    'store builds without configuration show a bilingual error, never demo mode',
    (tester) async {
      await tester.pumpWidget(const ConfigurationErrorApp());
      expect(find.byKey(const Key('config.error')), findsOneWidget);
      expect(find.text('إعدادات مفقودة'), findsOneWidget);
      expect(find.textContaining('démonstration'), findsNothing);
    },
  );
}
