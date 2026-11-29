import 'dart:io';

import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_test/flutter_test.dart';
import 'package:underground_scan_ai/features/reports/application/report_builder.dart';
import 'package:underground_scan_ai/l10n/app_localizations.dart';

import 'report_samples.dart';

void main() {
  for (final lang in ['fr', 'ar']) {
    test('builds a valid PDF in $lang', () async {
      final bytes = await buildReportPdf(
        sampleReport(),
        loadFonts(),
        lookupAppLocalizations(Locale(lang)),
      );
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
      expect(bytes.length, lessThan(2 * 1024 * 1024));
      final out = Platform.environment['REPORT_OUT'];
      if (out != null) File('$out/report_$lang.pdf').writeAsBytesSync(bytes);
    });
  }

  test('long tables flow over several pages', () async {
    final short = await buildReportPdf(
      sampleReport(),
      loadFonts(),
      lookupAppLocalizations(const Locale('fr')),
    );
    final long = await buildReportPdf(
      sampleReport(repeat: 40),
      loadFonts(),
      lookupAppLocalizations(const Locale('fr')),
    );
    int pages(List<int> b) =>
        RegExp(r'/Type\s*/Page[^s]').allMatches(String.fromCharCodes(b)).length;
    expect(pages(long), greaterThan(pages(short)));
  });
}
