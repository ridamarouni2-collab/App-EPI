import 'dart:typed_data';

import '../../models/ai_observation.dart';

enum AnalyzerKind {
  /// Classical image processing; scores are uncalibrated heuristics.
  heuristic,

  /// A trained on-device model (e.g. TensorFlow Lite) with a published
  /// evaluation on representative site photos.
  trainedModel,
}

class AnalyzerInfo {
  const AnalyzerInfo({
    required this.id,
    required this.version,
    required this.kind,
    required this.calibrated,
    required this.indicators,
  });

  final String id;
  final String version;
  final AnalyzerKind kind;

  /// Whether scores have been calibrated against labelled site photos.
  final bool calibrated;

  /// Indicators this analyzer can propose.
  final Set<VisualIndicator> indicators;
}

class Detection {
  const Detection({
    required this.indicator,
    required this.box,
    required this.score,
    this.details = const {},
  });

  final VisualIndicator indicator;
  final NormRect box;
  final double score;
  final Map<String, Object?> details;
}

enum AnalysisError { unsupportedFormat, imageTooSmall }

class AnalysisOutcome {
  const AnalysisOutcome({required this.detections, this.error, this.analyzedWidth = 0, this.analyzedHeight = 0});

  final List<Detection> detections;
  final AnalysisError? error;
  final int analyzedWidth;
  final int analyzedHeight;
}

/// On-device analyzer of *visible surface evidence*. Implementations must
/// never claim to see below the surface.
abstract class VisualAnalyzer {
  AnalyzerInfo get info;

  Future<AnalysisOutcome> analyze(Uint8List encodedImage);
}
