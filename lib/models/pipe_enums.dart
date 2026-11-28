enum PipeMaterial { pvc, pehd, ppr, other, unknown }

/// Where a piece of infrastructure information comes from.
enum SourceType {
  /// Output of the AI image analysis: always a hypothesis.
  aiHypothesis,

  /// Visible surface evidence noted by a person (cover, marking...).
  visualObservation,

  /// Engineering / as-built drawings.
  engineeringDrawing,

  /// Confirmed on site (excavation, inspection camera...).
  fieldVerification,

  /// Ground Penetrating Radar survey (future device integration).
  gprSurvey;

  /// Only these sources can provide a trustworthy depth value.
  bool get canProvideDepth =>
      this == engineeringDrawing || this == fieldVerification || this == gprSurvey;
}
