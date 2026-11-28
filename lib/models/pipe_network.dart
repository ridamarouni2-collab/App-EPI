import 'firestore_fields.dart';
import 'geo.dart';
import 'pipe_enums.dart';
import 'record_meta.dart';
import 'verification_status.dart';

/// Shared business rules for anything describing a buried pipe.
List<String> validatePipeEvidence({
  required SourceType sourceType,
  required VerificationStatus status,
  required double? knownDepthMeters,
  required double? diameterMm,
}) =>
    [
      // Never invent depth: only documented / measured sources may carry one.
      if (knownDepthMeters != null && !sourceType.canProvideDepth) 'depth_requires_validated_source',
      if (knownDepthMeters != null && (knownDepthMeters < 0 || knownDepthMeters > 50)) 'depth_out_of_range',
      // An AI output can never become documented / verified by itself.
      if (sourceType == SourceType.aiHypothesis && !VerificationStatus.allowedForAi.contains(status))
        'ai_hypothesis_cannot_be_confirmed',
      if (diameterMm != null && (diameterMm <= 0 || diameterMm > 3000)) 'diameter_out_of_range',
    ];

/// A pipeline network (route) as specified: pipe_id, material, diameter,
/// route coordinates, known depth, source, verification status...
class PipeNetwork implements SiteRecord {
  const PipeNetwork({
    required this.meta,
    required this.pipeId,
    required this.material,
    required this.sourceType,
    required this.verificationStatus,
    this.diameterMm,
    this.coordinateSystem = CoordinateSystem.localSite,
    this.routeCoordinates = const [],
    this.knownDepthMeters,
    this.depthReference,
    this.comments,
    this.attachedImages = const [],
    this.startLabel,
    this.endLabel,
  });

  @override
  final RecordMeta meta;

  /// Named start / end of the route (e.g. "Vanne V12", "Regard R3").
  final String? startLabel;
  final String? endLabel;

  /// Business identifier (e.g. "EF-PEHD-02").
  final String pipeId;
  final PipeMaterial material;
  final double? diameterMm;
  final CoordinateSystem coordinateSystem;
  final List<RoutePoint> routeCoordinates;

  /// Depth from validated documentation or measurement only.
  final double? knownDepthMeters;

  /// Where the depth comes from (drawing number, survey reference...).
  final String? depthReference;
  final SourceType sourceType;
  final VerificationStatus verificationStatus;
  final String? comments;

  /// Ids of `scan_images` documents.
  final List<String> attachedImages;

  @override
  String get auditLabel => pipeId;

  @override
  List<String> validate() => [
        if (pipeId.trim().isEmpty) 'pipe_id_required',
        ...validatePipeEvidence(
          sourceType: sourceType,
          status: verificationStatus,
          knownDepthMeters: knownDepthMeters,
          diameterMm: diameterMm,
        ),
        if (knownDepthMeters != null && (depthReference ?? '').trim().isEmpty)
          'depth_reference_required',
        if (routeCoordinates.length == 1) 'route_needs_2_points',
        if (routeCoordinates.length > maxRoutePoints) 'route_too_long',
      ];

  static const maxRoutePoints = 500;

  @override
  Map<String, Object?> toFields() => {
        'pipe_id': pipeId,
        'start_label': startLabel,
        'end_label': endLabel,
        'material': Fields.enumWire(material),
        'diameter_mm': diameterMm,
        'coordinate_system': Fields.enumWire(coordinateSystem),
        'route_coordinates': [for (final p in routeCoordinates) p.toMap()],
        'known_depth': knownDepthMeters,
        'depth_reference': depthReference,
        'source_type': Fields.enumWire(sourceType),
        'verification_status': verificationStatus.firestoreValue,
        'comments': comments,
        'attached_images': attachedImages,
      };

  factory PipeNetwork.fromMap(String id, Map<String, Object?> m) => PipeNetwork(
        meta: RecordMeta.fromMap(id, m),
        pipeId: Fields.string(m['pipe_id']),
        material: Fields.enumFrom(PipeMaterial.values, m['material'], PipeMaterial.unknown),
        diameterMm: Fields.doubleOrNull(m['diameter_mm']),
        coordinateSystem: Fields.enumFrom(
            CoordinateSystem.values, m['coordinate_system'], CoordinateSystem.localSite),
        routeCoordinates: RoutePoint.listFrom(m['route_coordinates']),
        knownDepthMeters: Fields.doubleOrNull(m['known_depth']),
        depthReference: Fields.stringOrNull(m['depth_reference']),
        sourceType: Fields.enumFrom(SourceType.values, m['source_type'], SourceType.aiHypothesis),
        verificationStatus:
            VerificationStatus.fromFirestore(Fields.string(m['verification_status'])),
        comments: Fields.stringOrNull(m['comments']),
        attachedImages: Fields.strings(m['attached_images']),
        startLabel: Fields.stringOrNull(m['start_label']),
        endLabel: Fields.stringOrNull(m['end_label']),
      );

  PipeNetwork copyWith({
    RecordMeta? meta,
    VerificationStatus? verificationStatus,
    SourceType? sourceType,
    double? knownDepthMeters,
    String? depthReference,
    String? comments,
    List<RoutePoint>? routeCoordinates,
    List<String>? attachedImages,
  }) =>
      PipeNetwork(
        meta: meta ?? this.meta,
        pipeId: pipeId,
        material: material,
        diameterMm: diameterMm,
        coordinateSystem: coordinateSystem,
        routeCoordinates: routeCoordinates ?? this.routeCoordinates,
        knownDepthMeters: knownDepthMeters ?? this.knownDepthMeters,
        depthReference: depthReference ?? this.depthReference,
        sourceType: sourceType ?? this.sourceType,
        verificationStatus: verificationStatus ?? this.verificationStatus,
        comments: comments ?? this.comments,
        attachedImages: attachedImages ?? this.attachedImages,
        startLabel: startLabel,
        endLabel: endLabel,
      );
}
