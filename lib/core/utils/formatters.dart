import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/geo.dart';

String formatDateTime(BuildContext context, DateTime t) {
  final locale = Localizations.localeOf(context).toLanguageTag();
  return DateFormat.yMMMd(locale).add_Hm().format(t);
}

String formatBytes(int bytes) {
  if (bytes < 1024) return '$bytes o';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} Ko';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} Mo';
}

/// Coordinates are technical values: always shown left-to-right with dots.
String formatPosition(GeoPosition p) =>
    '${p.latitude.toStringAsFixed(6)}, ${p.longitude.toStringAsFixed(6)}';

String formatAccuracy(double meters) => meters.toStringAsFixed(meters < 10 ? 1 : 0);

String formatDate(BuildContext context, DateTime t) =>
    DateFormat.yMMMd(Localizations.localeOf(context).toLanguageTag()).format(t);
