import 'firestore_fields.dart';
import 'geo.dart';
import 'pipe_enums.dart';
import 'pipe_network.dart';
import 'record_meta.dart';
import 'verification_status.dart';

/// One straight run of a network between two points. Segments of the same
/// network can have different evidence levels.
class PipeSegment implements SiteRecord {
  const PipeSegment({
    required this.meta,
    required this.networkId,
    required this.startPoint,
    required this.endPoint,
    required this.material,
    required this.sourceType,
    required this.verificationStatus,
    this.coordinateSystem = CoordinateSystem.localSite,
    this.diameterMm,
    this.knownDepthMeters,
    this.depthReference,
    this.comments,
    this.attachedImages = const [],
  });

  @override
  final RecordMeta meta;
  final String networkId;
  final RoutePoint startPoint;
  final RoutePoint endPoint;
  final CoordinateSystem coordinateSystem;
  final PipeMaterial material;
  final double? diameterMm;
  final double? knownDepthMeters;
  final String? depthReference;
  final SourceType sourceType;
  final VerificationStatus verificationStatus;
  final String? comments;
  final List<String> attachedImages;

  @override
  String get auditLabel => 'segment:$networkId';

  @override
  List<String> validate() => [
        if (networkId.isEmpty) 'network_required',
        if (startPoint == endPoint) 'zero_length_segment',
        ...validatePipeEvidence(
          sourceType: sourceType,
          status: verificationStatus,
          knownDepthMeters: knownDepthMeters,
          diameterMm: diameterMm,
        ),
        if (knownDepthMeters != null && (depthReference ?? '').trim().isEmpty)
          'depth_reference_required',
      ];

  @override
  Map<String, Object?> toFields() => {
        'network_id': networkId,
        'start_point': startPoint.toMap(),
        'end_point': endPoint.toMap(),
        'coordinate_system': Fields.enumWire(coordinateSystem),
        'material': Fields.enumWire(material),
        'diameter_mm': diameterMm,
        'known_depth': knownDepthMeters,
        'depth_reference': depthReference,
        'source_type': Fields.enumWire(sourceType),
        'verification_status': verificationStatus.firestoreValue,
        'comments': comments,
        'attached_images': attachedImages,
      };

  factory PipeSegment.fromMap(String id, Map<String, Object?> m) => PipeSegment(
        meta: RecordMeta.fromMap(id, m),
        networkId: Fields.string(m['network_id']),
        startPoint: RoutePoint.fromMap(Fields.map(m['start_point'])) ?? const RoutePoint(0, 0),
        endPoint: RoutePoint.fromMap(Fields.map(m['end_point'])) ?? const RoutePoint(0, 0),
        coordinateSystem: Fields.enumFrom(
            CoordinateSystem.values, m['coordinate_system'], CoordinateSystem.localSite),
        material: Fields.enumFrom(PipeMaterial.values, m['material'], PipeMaterial.unknown),
        diameterMm: Fields.doubleOrNull(m['diameter_mm']),
        knownDepthMeters: Fields.doubleOrNull(m['known_depth']),
        depthReference: Fields.stringOrNull(m['depth_reference']),
        sourceType: Fields.enumFrom(SourceType.values, m['source_type'], SourceType.aiHypothesis),
        verificationStatus:
            VerificationStatus.fromFirestore(Fields.string(m['verification_status'])),
        comments: Fields.stringOrNull(m['comments']),
        attachedImages: Fields.strings(m['attached_images']),
      );

  /// Evidence of this run of the route; replaces the network default.
  PipeSegment withEvidence({
    required SourceType sourceType,
    required VerificationStatus verificationStatus,
    double? knownDepthMeters,
    String? depthReference,
    String? comments,
  }) =>
      PipeSegment(
        meta: meta,
        networkId: networkId,
        startPoint: startPoint,
        endPoint: endPoint,
        coordinateSystem: coordinateSystem,
        material: material,
        diameterMm: diameterMm,
        knownDepthMeters: knownDepthMeters,
        depthReference: depthReference,
        sourceType: sourceType,
        verificationStatus: verificationStatus,
        comments: comments,
        attachedImages: attachedImages,
      );
}
