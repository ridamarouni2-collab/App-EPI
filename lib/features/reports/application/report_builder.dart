import 'dart:math' as math;
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as crypto;
import 'package:image/image.dart' as img;
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../core/utils/geometry.dart';
import '../../../core/utils/l10n_extensions.dart';
import '../../../l10n/app_localizations.dart';
import '../../../models/ai_observation.dart';
import '../../../models/annotation.dart';
import '../../../models/corrective_action.dart';
import '../../../models/geo.dart';
import '../../../models/map_reference.dart';
import '../../../models/pipe_network.dart';
import '../../../models/risk_zone.dart';
import '../../../models/scan_image.dart';
import '../../../models/scan_session.dart';
import '../../../models/verification_status.dart';

class ReportFonts {
  const ReportFonts({
    required this.regular,
    required this.bold,
    required this.arabic,
    required this.arabicBold,
  });
  final pw.Font regular;
  final pw.Font bold;
  final pw.Font arabic;
  final pw.Font arabicBold;
}

/// A photo included in the report, with its (downscaled) bytes.
class ReportPhoto {
  const ReportPhoto(this.image, this.bytes);
  final ScanImage image;
  final Uint8List bytes;
}

/// Everything a report contains. Built from the repositories by the service.
class ReportData {
  const ReportData({
    required this.companyName,
    required this.siteName,
    required this.reference,
    required this.inspectorName,
    required this.generatedAt,
    required this.periodFrom,
    required this.periodTo,
    required this.appVersion,
    required this.sessions,
    required this.photos,
    required this.otherMedia,
    required this.networks,
    required this.runStatuses,
    required this.references,
    required this.zones,
    required this.actions,
    required this.observations,
    this.siteAddress,
  });

  final String companyName;
  final String siteName;
  final String? siteAddress;
  final String reference;
  final String inspectorName;
  final DateTime generatedAt;
  final DateTime periodFrom;
  final DateTime periodTo;
  final String appVersion;
  final List<ScanSession> sessions;
  final List<ReportPhoto> photos;

  /// Media not reproduced (videos, photos beyond the limit), listed with hash.
  final List<ScanImage> otherMedia;
  final List<PipeNetwork> networks;
  final Map<String, List<VerificationStatus>> runStatuses;
  final List<MapReference> references;
  final List<RiskZone> zones;
  final List<CorrectiveAction> actions;
  final List<AiObservation> observations;
}

/// Downscales a photo for the PDF (keeps the report small). The SHA-256
/// printed in the report is always the one of the original file.
Uint8List? downscaleForReport(Uint8List bytes, {int maxSide = 900}) {
  final im = img.decodeImage(bytes);
  if (im == null) return null;
  final scaled = math.max(im.width, im.height) > maxSide
      ? img.copyResize(
          im,
          width: im.width >= im.height ? maxSide : null,
          height: im.height > im.width ? maxSide : null,
        )
      : im;
  return Uint8List.fromList(img.encodeJpg(scaled, quality: 75));
}

final _arabic = RegExp(
  r'[\u0600-\u06FF\u0750-\u077F\uFB50-\uFDFF\uFE70-\uFEFF]',
);
final _latin = RegExp('[A-Za-zÀ-ÿ]');

/// Text that renders correctly in RTL documents. The PDF library mirrors
/// Latin letters inside RTL paragraphs, so Latin-only strings are drawn
/// left-to-right and mixed strings are split into script runs.
pw.Widget scriptText(String s, {required bool rtl, pw.TextStyle? style}) {
  if (!rtl || !_arabic.hasMatch(s)) {
    return pw.Text(
      s,
      style: style,
      textDirection: rtl ? pw.TextDirection.ltr : null,
    );
  }
  if (!_latin.hasMatch(s)) {
    return pw.Text(s, style: style, textDirection: pw.TextDirection.rtl);
  }
  // Mixed: group consecutive words by script, keep logical order, lay out RTL.
  final runs = <(bool, String)>[];
  for (final w in s.split(' ')) {
    final hasLatin = _latin.hasMatch(w), hasArabic = _arabic.hasMatch(w);
    // Words without letters (numbers, punctuation) stay with their neighbour.
    final latin = hasLatin || hasArabic
        ? hasLatin && !hasArabic
        : (runs.isNotEmpty && runs.last.$1);
    if (runs.isNotEmpty && runs.last.$1 == latin) {
      runs[runs.length - 1] = (latin, '${runs.last.$2} $w');
    } else {
      runs.add((latin, w));
    }
  }
  return pw.Wrap(
    spacing: 3,
    children: [
      for (final r in runs.reversed)
        pw.Text(
          r.$2,
          style: style,
          textDirection: r.$1 ? pw.TextDirection.ltr : pw.TextDirection.rtl,
        ),
    ],
  );
}

PdfColor _status(VerificationStatus s) => switch (s) {
  VerificationStatus.suspected => const PdfColor.fromInt(0xFFF39C12),
  VerificationStatus.documented => const PdfColor.fromInt(0xFF2F80ED),
  VerificationStatus.physicallyVerified => const PdfColor.fromInt(0xFF20A66A),
  VerificationStatus.rejected => const PdfColor.fromInt(0xFF7A8794),
};

const _navy = PdfColor.fromInt(0xFF10243B);
const _red = PdfColor.fromInt(0xFFD93636);
const _grey = PdfColor.fromInt(0xFF7A8794);
const _light = PdfColor.fromInt(0xFFF2F5F8);

const _keepWholeRows = 15;

Future<Uint8List> buildReportPdf(
  ReportData d,
  ReportFonts fonts,
  AppLocalizations l10n,
) async {
  // Independent of the UI: the report may be built outside the widget tree.
  await initializeDateFormatting(l10n.localeName);
  final rtl = l10n.localeName.startsWith('ar');
  final dir = rtl ? pw.TextDirection.rtl : pw.TextDirection.ltr;
  final dt = DateFormat.yMMMd(l10n.localeName).add_Hm();
  final dShort = DateFormat.yMMMd(l10n.localeName);
  final theme = pw.ThemeData.withFont(
    base: rtl ? fonts.arabic : fonts.regular,
    bold: rtl ? fonts.arabicBold : fonts.bold,
    fontFallback: rtl ? [fonts.regular] : [fonts.arabic],
  );
  final doc = pw.Document(
    title: '${l10n.reportTitle} ${d.reference}',
    author: d.inspectorName,
    creator: 'UNDERGROUND SCAN AI',
  );

  pw.Widget tx(String t, {pw.TextStyle? style}) =>
      scriptText(t, rtl: rtl, style: style);
  pw.Widget h1(String t) => pw.Padding(
    padding: const pw.EdgeInsets.only(top: 14, bottom: 6),
    child: tx(
      t,
      style: const pw.TextStyle(
        fontSize: 14,
        fontWeight: pw.FontWeight.bold,
        color: _navy,
      ),
    ),
  );
  pw.Widget small(String t, {PdfColor? color}) =>
      tx(t, style: pw.TextStyle(fontSize: 8, color: color ?? _grey));
  pw.Widget pill(String t, PdfColor c) => pw.Container(
    padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 2),
    decoration: pw.BoxDecoration(
      color: c,
      borderRadius: pw.BorderRadius.circular(6),
    ),
    child: tx(
      t,
      style: const pw.TextStyle(fontSize: 8, color: PdfColors.white),
    ),
  );
  pw.Widget table(
    List<String> headers,
    List<List<String>> rows, {
    List<double>? flex,
    bool withHeader = true,
  }) {
    if (rows.isEmpty) return small(l10n.reportNone);
    pw.Widget cell(String t, {bool header = false}) => pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3),
      child: tx(
        t,
        style: header
            ? const pw.TextStyle(
                fontSize: 8,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.white,
              )
            : const pw.TextStyle(fontSize: 8),
      ),
    );
    pw.Table build(List<List<String>> part, {required bool withHeader}) =>
        pw.Table(
          border: pw.TableBorder.all(color: _grey, width: 0.4),
          columnWidths: flex == null
              ? null
              : {
                  for (var i = 0; i < flex.length; i++)
                    i: pw.FlexColumnWidth(flex[i]),
                },
          defaultVerticalAlignment: pw.TableCellVerticalAlignment.middle,
          children: [
            if (withHeader)
              pw.TableRow(
                decoration: const pw.BoxDecoration(color: _navy),
                repeat: true,
                children: [for (final h in headers) cell(h, header: true)],
              ),
            for (final (i, r) in part.indexed)
              pw.TableRow(
                decoration: i.isOdd
                    ? const pw.BoxDecoration(color: _light)
                    : null,
                children: [for (final c in r) cell(c)],
              ),
          ],
        );
    return build(rows, withHeader: withHeader);
  }

  // A heading must never be left alone at the bottom of a page. Short
  // tables (the usual case) are kept whole, with their heading, on one page.
  // Long ones keep the heading with the header and first rows; the remaining
  // rows flow on as a spanning table (without a second header row).
  List<pw.Widget> section(
    String title,
    List<String> headers,
    List<List<String>> rows, {
    List<double>? flex,
  }) {
    pw.Widget keep(List<List<String>> part) => pw.Inseparable(
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          h1(title),
          table(headers, part, flex: flex),
        ],
      ),
    );
    if (rows.length <= _keepWholeRows) return [keep(rows)];
    return [
      keep(rows.take(3).toList()),
      table(headers, rows.skip(3).toList(), flex: flex, withHeader: false),
    ];
  }

  final warning = pw.Container(
    width: double.infinity,
    padding: const pw.EdgeInsets.all(8),
    color: _red,
    child: tx(
      l10n.hseWarning,
      style: const pw.TextStyle(
        color: PdfColors.white,
        fontWeight: pw.FontWeight.bold,
        fontSize: 10,
      ),
    ),
  );

  doc.addPage(
    pw.MultiPage(
      theme: theme,
      textDirection: dir,
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(32, 32, 32, 40),
      header: (ctx) => ctx.pageNumber == 1
          ? pw.SizedBox()
          : pw.Container(
              padding: const pw.EdgeInsets.only(bottom: 6),
              child: small(
                'UNDERGROUND SCAN AI · ${d.reference} · ${d.siteName}',
              ),
            ),
      footer: (ctx) => pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Row(
            children: [
              small(l10n.reportGenerated(dt.format(d.generatedAt))),
              pw.SizedBox(width: 10),
              small('v${d.appVersion}'),
            ],
          ),
          small('${ctx.pageNumber} / ${ctx.pagesCount}'),
        ],
      ),
      build: (ctx) => [
        // ----- Cover block
        pw.Container(
          padding: const pw.EdgeInsets.all(14),
          color: _navy,
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              tx(
                'UNDERGROUND SCAN AI',
                style: const pw.TextStyle(
                  color: PdfColors.white,
                  fontSize: 10,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(height: 4),
              tx(
                l10n.reportTitle,
                style: const pw.TextStyle(
                  color: PdfColors.white,
                  fontSize: 20,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
        pw.SizedBox(height: 8),
        table(
          [l10n.reportField, l10n.reportValue],
          [
            [l10n.companyName, d.companyName],
            [
              l10n.siteName,
              '${d.siteName}${d.siteAddress == null ? '' : ' — ${d.siteAddress}'}',
            ],
            [l10n.reportReference, d.reference],
            [l10n.inspector, d.inspectorName],
            [l10n.reportDate, dt.format(d.generatedAt)],
            [
              l10n.reportPeriod,
              '${dShort.format(d.periodFrom)} – ${dShort.format(d.periodTo)}',
            ],
          ],
        ),
        pw.SizedBox(height: 8),
        warning,
        pw.SizedBox(height: 6),
        tx(l10n.reportDisclaimer, style: const pw.TextStyle(fontSize: 8)),

        // ----- Evidence legend
        h1(l10n.evidenceLevels),
        pw.Wrap(
          spacing: 6,
          runSpacing: 4,
          children: [
            for (final s in VerificationStatus.values)
              pill(s.label(l10n), _status(s)),
          ],
        ),

        // ----- Summary
        ...section(
          l10n.reportSummary,
          [l10n.reportItem, l10n.reportCount],
          [
            [l10n.statScanSessions, '${d.sessions.length}'],
            [l10n.mediaTitle, '${d.photos.length + d.otherMedia.length}'],
            [l10n.networksListTitle, '${d.networks.length}'],
            [l10n.aiAnalysisTitle, '${d.observations.length}'],
            [l10n.riskZonesTitle, '${d.zones.where((z) => z.isOpen).length}'],
            [l10n.correctiveActionsTitle, '${d.actions.length}'],
          ],
        ),

        // ----- Map
        // Heading and map stay together on one page.
        // Inseparable: heading, map and note always stay on one page.
        pw.Inseparable(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              h1(l10n.networkMapTitle),
              _mapWidget(d, l10n, rtl),
              small(l10n.reportMapNote),
            ],
          ),
        ),

        // ----- Networks
        ...section(
          l10n.networksListTitle,
          [
            l10n.pipeIdLabel,
            l10n.materialLabel,
            l10n.diameterLabel,
            l10n.lengthLabel,
            l10n.sourceTypeLabel,
            l10n.verificationStatusLabel,
            l10n.knownDepthLabel,
          ],
          [
            for (final n in d.networks)
              [
                n.pipeId,
                n.material.label(l10n),
                n.diameterMm == null
                    ? '—'
                    : '${n.diameterMm!.toStringAsFixed(0)} mm',
                '${routeLengthMeters(n.routeCoordinates, n.coordinateSystem).toStringAsFixed(1)} m',
                n.sourceType.label(l10n),
                _statusSummary(n, d.runStatuses[n.meta.id], l10n),
                n.knownDepthMeters == null
                    ? l10n.depthUnknown
                    : '${n.knownDepthMeters!.toStringAsFixed(2)} m (${n.depthReference ?? ''})',
              ],
          ],
          flex: const [1.6, 1, 1.1, 1.1, 1.6, 2, 1.8],
        ),

        // ----- Sessions
        ...section(
          l10n.statScanSessions,
          [
            l10n.reportReference,
            l10n.startedAt,
            l10n.inspector,
            l10n.areaDescription,
            l10n.positionLabel,
          ],
          [
            for (final s in d.sessions)
              [
                s.reference,
                dt.format(s.startedAt),
                s.inspectorName,
                s.areaDescription ?? '—',
                s.position == null
                    ? l10n.notAvailable
                    : '${s.position!.latitude.toStringAsFixed(6)}, ${s.position!.longitude.toStringAsFixed(6)}',
              ],
          ],
        ),

        // ----- Observations
        ...section(
          l10n.reportObservations,
          [
            l10n.indicatorLabel,
            l10n.reportOrigin,
            l10n.reviewStatusLabel,
            l10n.recommendedAction,
          ],
          [
            for (final o in d.observations)
              [
                o.indicator.label(l10n),
                o.origin == ObservationOrigin.automatic
                    ? '${l10n.scoreLabel(((o.confidence ?? 0) * 100).round())} (${o.method} ${o.methodVersion})'
                    : l10n.manualObservation,
                '${o.reviewStatus.label(l10n)} · ${o.verificationStatus.label(l10n)}',
                o.indicator.recommendedAction(l10n),
              ],
          ],
        ),
        if (d.observations.any((o) => o.origin == ObservationOrigin.automatic))
          small(l10n.reportAiNote),

        // ----- Risk zones
        ...section(
          l10n.riskZonesTitle,
          [
            l10n.zoneCode,
            l10n.zoneName,
            l10n.zoneTypeLabel,
            l10n.riskLevelLabel,
            l10n.reportStatus,
          ],
          [
            for (final z in d.zones)
              [
                z.code,
                z.name,
                z.geometry == ZoneGeometry.corridor
                    ? '${z.zoneType.label(l10n)} (±${z.bufferMeters?.toStringAsFixed(1)} m)'
                    : z.zoneType.label(l10n),
                z.riskLevel.label(l10n),
                z.isOpen ? l10n.zoneOpen : l10n.zoneClosed,
              ],
          ],
        ),

        // ----- Corrective actions
        ...section(
          l10n.correctiveActionsTitle,
          [
            l10n.actionTitleLabel,
            l10n.responsibleLabel,
            l10n.deadlineLabel,
            l10n.reportStatus,
          ],
          [
            for (final a in d.actions)
              [
                a.title,
                a.responsibleName,
                dShort.format(a.deadline),
                '${a.status.label(l10n)}${a.validationComment == null ? '' : ' — ${a.validationComment}'}',
              ],
          ],
        ),

        // ----- Photos
        h1(l10n.reportPhotos),
        if (d.photos.isEmpty) small(l10n.reportNone),
        pw.Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [for (final p in d.photos) _photo(p, l10n, dt, rtl)],
        ),
        if (d.otherMedia.isNotEmpty) ...[
          pw.SizedBox(height: 6),
          small(l10n.reportOtherMedia(d.otherMedia.length)),
          for (final m in d.otherMedia)
            small(
              '${m.storagePath.split('/').last} · ${m.contentType} · SHA-256 ${m.sha256}',
            ),
        ],

        // ----- Signatures (heading kept with the boxes)
        pw.Inseparable(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              h1(l10n.reportSignatures),
              pw.Row(
                children: [
                  for (final role in [
                    l10n.roleInspector,
                    l10n.roleHse,
                    l10n.roleMaintenance,
                  ])
                    pw.Expanded(
                      child: pw.Container(
                        margin: const pw.EdgeInsets.symmetric(horizontal: 4),
                        height: 90,
                        padding: const pw.EdgeInsets.all(6),
                        decoration: pw.BoxDecoration(
                          border: pw.Border.all(color: _grey),
                        ),
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            tx(
                              role,
                              style: const pw.TextStyle(
                                fontWeight: pw.FontWeight.bold,
                                fontSize: 9,
                              ),
                            ),
                            pw.SizedBox(height: 4),
                            small('${l10n.reportSignName} :'),
                            small('${l10n.reportDate} :'),
                            small('${l10n.reportSignature} :'),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    ),
  );
  return doc.save();
}

String _statusSummary(
  PipeNetwork n,
  List<VerificationStatus>? runs,
  AppLocalizations l10n,
) {
  final base = n.verificationStatus.label(l10n);
  if (runs == null ||
      runs.isEmpty ||
      runs.every((r) => r == n.verificationStatus)) {
    return base;
  }
  final counts = <VerificationStatus, int>{};
  for (final r in runs) {
    counts[r] = (counts[r] ?? 0) + 1;
  }
  return counts.entries
      .map((e) => '${e.key.label(l10n)} ×${e.value}')
      .join(', ');
}

pw.Widget _photo(
  ReportPhoto p,
  AppLocalizations l10n,
  DateFormat dt,
  bool rtl,
) {
  final i = p.image;
  final decoded = img.decodeImage(p.bytes);
  final ratio = decoded == null ? 4 / 3 : decoded.width / decoded.height;
  const w = 250.0;
  return pw.SizedBox(
    width: w,
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.SizedBox(
          width: w,
          height: w / ratio,
          child: pw.Stack(
            children: [
              pw.Positioned.fill(
                child: pw.Image(pw.MemoryImage(p.bytes), fit: pw.BoxFit.fill),
              ),
              if (i.annotations.isNotEmpty)
                pw.Positioned.fill(
                  child: pw.CustomPaint(
                    painter: (c, size) => _annotations(c, size, i.annotations),
                  ),
                ),
              for (final a in i.annotations.where(
                (a) => a.kind == AnnotationKind.label,
              ))
                pw.Positioned(
                  left: a.points.first.x * w,
                  top: a.points.first.y * w / ratio,
                  child: pw.Container(
                    padding: const pw.EdgeInsets.symmetric(
                      horizontal: 3,
                      vertical: 1,
                    ),
                    color: PdfColor.fromInt(a.color),
                    child: scriptText(
                      a.text ?? '',
                      rtl: rtl,
                      style: const pw.TextStyle(
                        fontSize: 7,
                        color: PdfColors.white,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        scriptText(
          '${i.captureSource == CaptureSource.gallery ? l10n.importedAt : l10n.capturedAt} ${dt.format(i.capturedAt)}',
          rtl: rtl,
          style: const pw.TextStyle(fontSize: 7),
        ),
        if (i.position != null)
          scriptText(
            '${i.position!.latitude.toStringAsFixed(5)}, ${i.position!.longitude.toStringAsFixed(5)}',
            rtl: rtl,
            style: const pw.TextStyle(fontSize: 7),
          ),
        scriptText(
          'SHA-256 ${i.sha256}',
          rtl: rtl,
          style: const pw.TextStyle(fontSize: 5, color: _grey),
        ),
      ],
    ),
  );
}

/// Annotations in PDF space (origin bottom-left: y is flipped).
void _annotations(PdfGraphics c, PdfPoint size, List<Annotation> list) {
  PdfPoint at(NormPoint p) => PdfPoint(p.x * size.x, (1 - p.y) * size.y);
  for (final a in list) {
    final color = PdfColor.fromInt(a.color);
    c
      ..setStrokeColor(color)
      ..setFillColor(color)
      ..setLineWidth(1.6);
    switch (a.kind) {
      case AnnotationKind.freehand:
        final first = at(a.points.first);
        c.moveTo(first.x, first.y);
        for (final p in a.points.skip(1)) {
          final q = at(p);
          c.lineTo(q.x, q.y);
        }
        c.strokePath();
      case AnnotationKind.arrow:
        if (a.points.length < 2) continue;
        final t = at(a.points[0]), h = at(a.points[1]);
        final ang = math.atan2(h.y - t.y, h.x - t.x);
        c
          ..moveTo(t.x, t.y)
          ..lineTo(h.x, h.y)
          ..moveTo(h.x, h.y)
          ..lineTo(h.x - 8 * math.cos(ang - 0.5), h.y - 8 * math.sin(ang - 0.5))
          ..moveTo(h.x, h.y)
          ..lineTo(h.x - 8 * math.cos(ang + 0.5), h.y - 8 * math.sin(ang + 0.5))
          ..strokePath();
      case AnnotationKind.circle:
        if (a.points.length < 2) continue;
        final ctr = at(a.points[0]), e = at(a.points[1]);
        final r = math.sqrt(
          math.pow(e.x - ctr.x, 2) + math.pow(e.y - ctr.y, 2),
        );
        c
          ..drawEllipse(ctr.x, ctr.y, r, r)
          ..strokePath();
      case AnnotationKind.label:
        // Drawn as a text overlay by the caller.
        break;
    }
  }
}

/// Vector map of the local frame: grid, zones, routes by run status, refs.
pw.Widget _mapWidget(ReportData d, AppLocalizations l10n, bool rtl) {
  final local = d.networks
      .where((n) => n.coordinateSystem == CoordinateSystem.localSite)
      .toList();
  final pts = <RoutePoint>[
    for (final n in local) ...n.routeCoordinates,
    for (final r in d.references) r.point,
    for (final z in d.zones) ...z.polygon,
    for (final z in d.zones) ...z.corridorRoute,
  ];
  if (pts.isEmpty) {
    return scriptText(
      l10n.reportNone,
      rtl: rtl,
      style: const pw.TextStyle(fontSize: 8, color: _grey),
    );
  }
  var minX = pts.map((p) => p.x).reduce(math.min),
      maxX = pts.map((p) => p.x).reduce(math.max);
  var minY = pts.map((p) => p.y).reduce(math.min),
      maxY = pts.map((p) => p.y).reduce(math.max);
  minX -= 3;
  minY -= 3;
  maxX += 3;
  maxY += 3;
  const width = 520.0;
  final scale = math.min(width / (maxX - minX), 300 / (maxY - minY));
  final height = (maxY - minY) * scale;
  PdfPoint at(RoutePoint p, PdfPoint size) =>
      PdfPoint((p.x - minX) * scale, (p.y - minY) * scale);
  pw.Widget label(RoutePoint p, String text, PdfColor color) => pw.Positioned(
    left: (p.x - minX) * scale + 4,
    top: height - (p.y - minY) * scale - 10,
    child: scriptText(
      text,
      rtl: rtl,
      style: pw.TextStyle(
        fontSize: 6.5,
        color: color,
        fontWeight: pw.FontWeight.bold,
      ),
    ),
  );
  return pw.Container(
    width: width,
    height: height,
    decoration: pw.BoxDecoration(
      border: pw.Border.all(color: _grey, width: 0.5),
    ),
    child: pw.Stack(
      children: [
        pw.CustomPaint(
          size: PdfPoint(width, height),
          painter: (c, size) {
            // 5 m grid (light: PDF colours ignore alpha without a graphic state)
            c.setStrokeColor(const PdfColor.fromInt(0xFFE3E9EF));
            c.setLineWidth(0.2);
            for (var x = minX.ceil(); x <= maxX; x++) {
              if (x % 5 != 0) continue;
              c
                ..moveTo((x - minX) * scale, 0)
                ..lineTo((x - minX) * scale, height);
            }
            for (var y = minY.ceil(); y <= maxY; y++) {
              if (y % 5 != 0) continue;
              c
                ..moveTo(0, (y - minY) * scale)
                ..lineTo(width, (y - minY) * scale);
            }
            c.strokePath();
            for (final z in d.zones.where((z) => z.isOpen)) {
              c
                ..saveContext()
                ..setGraphicState(const PdfGraphicState(opacity: 0.25))
                ..setFillColor(_red)
                ..setStrokeColor(_red);
              if (z.geometry == ZoneGeometry.polygon && z.polygon.length >= 3) {
                final f = at(z.polygon.first, size);
                c.moveTo(f.x, f.y);
                for (final p in z.polygon.skip(1)) {
                  final q = at(p, size);
                  c.lineTo(q.x, q.y);
                }
                c
                  ..closePath()
                  ..fillAndStrokePath();
              } else if (z.corridorRoute.length >= 2) {
                c
                  ..setLineWidth(2 * (z.bufferMeters ?? 0) * scale)
                  ..setLineCap(PdfLineCap.round);
                final f = at(z.corridorRoute.first, size);
                c.moveTo(f.x, f.y);
                for (final p in z.corridorRoute.skip(1)) {
                  final q = at(p, size);
                  c.lineTo(q.x, q.y);
                }
                c.strokePath();
              }
              c.restoreContext();
            }
            for (final n in local) {
              final runs = d.runStatuses[n.meta.id] ?? const [];
              final r = n.routeCoordinates;
              for (var i = 0; i + 1 < r.length; i++) {
                final s = i < runs.length ? runs[i] : n.verificationStatus;
                final a = at(r[i], size), b = at(r[i + 1], size);
                c
                  ..setStrokeColor(_status(s))
                  ..setLineWidth(2.2)
                  ..setLineCap(PdfLineCap.round)
                  ..moveTo(a.x, a.y)
                  ..lineTo(b.x, b.y)
                  ..strokePath();
              }
            }
            c.setFillColor(_navy);
            for (final ref in d.references) {
              final p = at(ref.point, size);
              c
                ..moveTo(p.x, p.y + 4)
                ..lineTo(p.x + 3.5, p.y - 2.5)
                ..lineTo(p.x - 3.5, p.y - 2.5)
                ..closePath()
                ..fillPath();
            }
          },
        ),
        for (final n in local)
          if (n.routeCoordinates.isNotEmpty)
            label(n.routeCoordinates.first, n.pipeId, _navy),
        for (final r in d.references) label(r.point, r.name, _navy),
        for (final z in d.zones.where((z) => z.isOpen))
          if ((z.polygon.isNotEmpty ? z.polygon : z.corridorRoute).isNotEmpty)
            label(
              (z.polygon.isNotEmpty ? z.polygon : z.corridorRoute).last,
              z.code,
              _red,
            ),
        pw.Positioned(
          right: 6,
          bottom: 4,
          child: scriptText(
            '${l10n.reportGridStep} 5 m',
            rtl: rtl,
            style: const pw.TextStyle(fontSize: 6.5, color: _grey),
          ),
        ),
      ],
    ),
  );
}

String sha256OfPdf(Uint8List bytes) => crypto.sha256.convert(bytes).toString();
