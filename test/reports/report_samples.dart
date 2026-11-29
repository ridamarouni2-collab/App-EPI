import 'dart:io';
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:pdf/widgets.dart' as pw;
import 'package:underground_scan_ai/features/reports/application/report_builder.dart';
import 'package:underground_scan_ai/models/ai_observation.dart';
import 'package:underground_scan_ai/models/annotation.dart';
import 'package:underground_scan_ai/models/corrective_action.dart';
import 'package:underground_scan_ai/models/geo.dart';
import 'package:underground_scan_ai/models/map_reference.dart';
import 'package:underground_scan_ai/models/pipe_enums.dart';
import 'package:underground_scan_ai/models/pipe_network.dart';
import 'package:underground_scan_ai/models/record_meta.dart';
import 'package:underground_scan_ai/models/risk_zone.dart';
import 'package:underground_scan_ai/models/scan_image.dart';
import 'package:underground_scan_ai/models/scan_session.dart';
import 'package:underground_scan_ai/models/verification_status.dart';

ReportFonts loadFonts() {
  pw.Font f(String n) => pw.Font.ttf(
    File('assets/fonts/$n').readAsBytesSync().buffer.asByteData(),
  );
  return ReportFonts(
    regular: f('NotoSans-Regular.ttf'),
    bold: f('NotoSans-Bold.ttf'),
    arabic: f('NotoNaskhArabic-Regular.ttf'),
    arabicBold: f('NotoNaskhArabic-Bold.ttf'),
  );
}

/// TEST FIXTURE (not demo data shown in the app): a plausible inspection.
/// [repeat] multiplies sessions and observations, to exercise long tables.
ReportData sampleReport({int repeat = 1}) {
  final photo = img.Image(width: 640, height: 480);
  img.fill(photo, color: img.ColorRgb8(150, 148, 144));
  img.fillCircle(
    photo,
    x: 320,
    y: 240,
    radius: 120,
    color: img.ColorRgb8(90, 90, 90),
  );
  final bytes = Uint8List.fromList(img.encodeJpg(photo));
  const m = RecordMeta(id: 'img1', siteId: 's1', createdBy: 'u');
  final image = ScanImage(
    meta: m,
    sessionId: 'sess1',
    storagePath: 'sites/s1/scan_sessions/sess1/a.jpg',
    contentType: 'image/jpeg',
    sizeBytes: bytes.length,
    sha256: 'ab' * 32,
    capturedAt: DateTime(2026, 11, 20, 9, 30),
    position: const GeoPosition(
      latitude: 33.573110,
      longitude: -7.589843,
      accuracyMeters: 6,
    ),
    annotations: const [
      Annotation(
        kind: AnnotationKind.circle,
        points: [NormPoint(0.5, 0.5), NormPoint(0.69, 0.5)],
        color: 0xFFD93636,
      ),
      Annotation(
        kind: AnnotationKind.arrow,
        points: [NormPoint(0.1, 0.9), NormPoint(0.35, 0.6)],
        color: 0xFFF39C12,
      ),
      Annotation(
        kind: AnnotationKind.label,
        points: [NormPoint(0.7, 0.15)],
        color: 0xFF20A66A,
        text: 'Tampon T3',
      ),
    ],
  );
  PipeNetwork net(
    String id,
    List<RoutePoint> r,
    SourceType src,
    VerificationStatus s, {
    double? depth,
    String? ref,
  }) => PipeNetwork(
    meta: RecordMeta(id: id, siteId: 's1'),
    pipeId: id,
    material: PipeMaterial.pehd,
    diameterMm: 63,
    sourceType: src,
    verificationStatus: s,
    routeCoordinates: r,
    knownDepthMeters: depth,
    depthReference: ref,
  );
  return ReportData(
    companyName: 'Société Industrielle Exemple',
    siteName: 'Usine Nord',
    siteAddress: 'Zone industrielle, lot 12',
    reference: 'RPT-20261128-1530',
    inspectorName: 'Inès Benali',
    generatedAt: DateTime(2026, 11, 28, 15, 30),
    periodFrom: DateTime(2026, 11, 1),
    periodTo: DateTime(2026, 11, 28),
    appVersion: '0.7.0',
    sessions: [
      for (var i = 0; i < repeat; i++)
        ScanSession(
          meta: const RecordMeta(id: 'sess1', siteId: 's1'),
          reference: 'SCAN-20261120-093000',
          inspectorId: 'u',
          inspectorName: 'Inès Benali',
          startedAt: DateTime(2026, 11, 20, 9, 30),
          areaDescription: 'Entrepôt B, travée 3',
          position: const GeoPosition(latitude: 33.5731, longitude: -7.5898),
        ),
    ],
    photos: [ReportPhoto(image, bytes)],
    otherMedia: [
      ScanImage(
        meta: const RecordMeta(id: 'v1', siteId: 's1'),
        sessionId: 'sess1',
        storagePath: 'sites/s1/scan_sessions/sess1/v.mp4',
        contentType: 'video/mp4',
        sizeBytes: 100,
        sha256: 'cd' * 32,
        capturedAt: DateTime(2026, 11, 20),
        mediaType: MediaType.video,
      ),
    ],
    networks: [
      net(
        'EF-PEHD-02',
        const [
          RoutePoint(-10, -4),
          RoutePoint(0, -4),
          RoutePoint(0, 6),
          RoutePoint(12, 6),
        ],
        SourceType.engineeringDrawing,
        VerificationStatus.documented,
        depth: 0.8,
        ref: 'Plan P-104 rév. C',
      ),
      net(
        'EF-PVC-07',
        const [RoutePoint(-6, 10), RoutePoint(8, 12)],
        SourceType.aiHypothesis,
        VerificationStatus.suspected,
      ),
    ],
    runStatuses: const {
      'EF-PEHD-02': [
        VerificationStatus.documented,
        VerificationStatus.physicallyVerified,
        VerificationStatus.documented,
      ],
    },
    references: [
      const MapReference(
        meta: RecordMeta(id: 'r', siteId: 's1'),
        name: 'Poteau C4',
        point: RoutePoint(5, 0),
      ),
    ],
    zones: [
      const RiskZone(
        meta: RecordMeta(id: 'z', siteId: 's1'),
        code: 'NP-EF-PEHD-02',
        name: 'Interdiction de perçage',
        zoneType: RiskZoneType.drillingProhibited,
        riskLevel: RiskLevel.critical,
        geometry: ZoneGeometry.corridor,
        corridorRoute: [
          RoutePoint(-10, -4),
          RoutePoint(0, -4),
          RoutePoint(0, 6),
          RoutePoint(12, 6),
        ],
        bufferMeters: 1.5,
      ),
    ],
    actions: [
      CorrectiveAction(
        meta: const RecordMeta(id: 'a', siteId: 's1'),
        title: 'Marquer le corridor au sol',
        responsibleName: 'Équipe maintenance',
        deadline: DateTime(2026, 12, 5),
        status: ActionStatus.validated,
        validatedBy: 'h',
        validationComment: 'Marquage vérifié',
      ),
    ],
    observations: [
      for (var i = 0; i < repeat; i++)
        AiObservation(
          meta: const RecordMeta(id: 'o', siteId: 's1'),
          imageId: 'img1',
          sessionId: 'sess1',
          indicator: VisualIndicator.inspectionCover,
          origin: ObservationOrigin.automatic,
          box: const NormRect(0.3, 0.25, 0.4, 0.5),
          confidence: 0.52,
          method: 'surface-cv',
          methodVersion: '1.0.0',
          analyzedAt: DateTime(2026, 11, 20, 10),
          reviewStatus: ReviewStatus.confirmedVisual,
          reviewedBy: 'h',
        ),
    ],
  );
}
