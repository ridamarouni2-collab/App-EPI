import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart' show Locale;
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../../core/backend/repository_providers.dart';
import '../../../core/constants/app_constants.dart';
import '../../../l10n/app_localizations.dart';
import '../../../models/app_user.dart';
import '../../../models/inspection.dart';
import '../../../models/record_meta.dart';
import '../../../models/report.dart';
import '../../../models/scan_image.dart';
import '../../../models/site.dart';
import '../../../repositories/media_storage_repository.dart';
import '../../../repositories/record_repository.dart';
import '../../authentication/application/auth_providers.dart';
import '../../network_map/application/network_service.dart';
import 'report_builder.dart';

final reportFontsProvider = FutureProvider<ReportFonts>((ref) async {
  Future<pw.Font> f(String n) async =>
      pw.Font.ttf(await rootBundle.load('assets/fonts/$n'));
  return ReportFonts(
    regular: await f('NotoSans-Regular.ttf'),
    bold: await f('NotoSans-Bold.ttf'),
    arabic: await f('NotoNaskhArabic-Regular.ttf'),
    arabicBold: await f('NotoNaskhArabic-Bold.ttf'),
  );
});

final siteReportsProvider = StreamProvider.family<List<Report>, String>(
  (ref, siteId) => ref.watch(reportsRepositoryProvider).watchBySite(siteId),
);

/// Opens the system share / print sheet (overridable in tests).
final pdfSharerProvider =
    Provider<Future<void> Function(Uint8List bytes, String filename)>(
      (ref) =>
          (bytes, filename) async =>
              Printing.sharePdf(bytes: bytes, filename: filename),
    );

final reportServiceProvider = Provider<ReportService>(
  (ref) => ReportService(ref),
);

class ReportResult {
  const ReportResult(this.report, this.bytes);
  final Report report;
  final Uint8List bytes;
}

class ReportService {
  ReportService(this._ref, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final Ref _ref;
  final DateTime Function() _clock;

  /// Photos reproduced in a report (the rest are listed with their hash).
  static const maxPhotos = 40;

  static String referenceFor(String prefix, DateTime t) =>
      '$prefix-${DateFormat('yyyyMMdd-HHmmss').format(t)}';

  Future<ReportResult> generate({
    required Site site,
    required DateTime from,
    required DateTime to,
    required Locale locale,
    bool includePhotos = true,
  }) async {
    final AppUser user =
        _ref.read(currentUserProvider) ?? (throw const NotSignedInException());
    final sid = site.meta.id;
    final now = _clock();
    final end = DateTime(to.year, to.month, to.day, 23, 59, 59);

    final sessions =
        (await _ref.read(scanSessionsRepositoryProvider).watchBySite(sid).first)
            .where(
              (s) => !s.startedAt.isBefore(from) && !s.startedAt.isAfter(end),
            )
            .toList()
          ..sort((a, b) => a.startedAt.compareTo(b.startedAt));
    final sessionIds = {for (final s in sessions) s.meta.id};
    final media =
        (await _ref.read(scanImagesRepositoryProvider).watchBySite(sid).first)
            .where((i) => sessionIds.contains(i.sessionId))
            .toList()
          ..sort((a, b) => a.capturedAt.compareTo(b.capturedAt));
    final networks = await _ref
        .read(pipeNetworksRepositoryProvider)
        .watchBySite(sid)
        .first;
    final segments = await _ref
        .read(pipeSegmentsRepositoryProvider)
        .watchBySite(sid)
        .first;
    final mediaIds = {for (final m in media) m.meta.id};
    final observations =
        (await _ref
                .read(aiObservationsRepositoryProvider)
                .watchBySite(sid)
                .first)
            .where((o) => mediaIds.contains(o.imageId))
            .toList();

    final photos = <ReportPhoto>[];
    final other = <ScanImage>[];
    final storage = _ref.read(mediaStorageRepositoryProvider);
    for (final m in media) {
      if (!includePhotos || m.isVideo || photos.length >= maxPhotos) {
        other.add(m);
        continue;
      }
      final small = downscaleForReport(await storage.download(m.storagePath));
      small == null ? other.add(m) : photos.add(ReportPhoto(m, small));
    }

    final inspection = await _ref
        .read(inspectionsRepositoryProvider)
        .create(
          Inspection(
            meta: RecordMeta.draft(sid),
            reference: referenceFor('INS', now),
            inspectorId: user.id,
            inspectionDate: now,
            status: InspectionStatus.completed,
            scope:
                '${DateFormat('yyyy-MM-dd').format(from)} / ${DateFormat('yyyy-MM-dd').format(to)}',
            scanSessionIds: sessionIds.toList(),
          ),
        );

    final reference = referenceFor('RPT', now);
    final bytes = await buildReportPdf(
      ReportData(
        companyName: site.companyName,
        siteName: site.name,
        siteAddress: site.address,
        reference: reference,
        inspectorName: user.displayName,
        generatedAt: now,
        periodFrom: from,
        periodTo: to,
        appVersion: AppConstants.appVersion,
        sessions: sessions,
        photos: photos,
        otherMedia: other,
        networks: networks,
        runStatuses: {
          for (final n in networks)
            n.meta.id: [
              for (final e in NetworkService.evidence(n, segments)) e.status,
            ],
        },
        references: await _ref
            .read(mapReferencesRepositoryProvider)
            .watchBySite(sid)
            .first,
        zones: await _ref
            .read(riskZonesRepositoryProvider)
            .watchBySite(sid)
            .first,
        actions: await _ref
            .read(correctiveActionsRepositoryProvider)
            .watchBySite(sid)
            .first,
        observations: observations,
      ),
      await _ref.read(reportFontsProvider.future),
      lookupAppLocalizations(locale),
    );

    final reportId = randomId();
    final stored = await storage.uploadReport(
      siteId: sid,
      reportId: reportId,
      bytes: bytes,
      uploadedBy: user.id,
    );
    final report = await _ref
        .read(reportsRepositoryProvider)
        .create(
          Report(
            meta: RecordMeta.draft(sid),
            reference: reference,
            inspectionId: inspection.meta.id,
            storagePath: stored.path,
            sha256: stored.sha256,
            authorName: user.displayName,
            periodFrom: from,
            periodTo: to,
            sizeBytes: stored.sizeBytes,
            language: locale.languageCode,
          ),
        );
    return ReportResult(report, bytes);
  }

  Future<void> open(Report r) async {
    final bytes = await _ref
        .read(mediaStorageRepositoryProvider)
        .download(r.storagePath);
    await _ref.read(pdfSharerProvider)(bytes, '${r.reference}.pdf');
  }
}
