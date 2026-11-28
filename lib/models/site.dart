import 'firestore_fields.dart';
import 'geo.dart';
import 'record_meta.dart';

/// Industrial site (factory). Its `site_id` is its own id.
class Site implements SiteRecord {
  const Site({
    required this.meta,
    required this.name,
    required this.companyName,
    this.address,
    this.location,
    this.localOriginDescription,
  });

  @override
  final RecordMeta meta;
  final String name;
  final String companyName;
  final String? address;

  /// Optional GPS position of the site entrance / reference.
  final GeoPosition? location;

  /// Physical description of the local-coordinate origin used indoors
  /// (e.g. "NE corner of column C4, floor level").
  final String? localOriginDescription;

  @override
  String get auditLabel => name;

  @override
  List<String> validate() => [
        if (name.trim().isEmpty) 'name_required',
        if (companyName.trim().isEmpty) 'company_name_required',
      ];

  @override
  Map<String, Object?> toFields() => {
        'name': name,
        'company_name': companyName,
        'address': address,
        'location': location?.toMap(),
        'local_origin_description': localOriginDescription,
      };

  factory Site.fromMap(String id, Map<String, Object?> m) => Site(
        meta: RecordMeta.fromMap(id, m),
        name: Fields.string(m['name']),
        companyName: Fields.string(m['company_name']),
        address: Fields.stringOrNull(m['address']),
        location: GeoPosition.fromMap(m['location']),
        localOriginDescription: Fields.stringOrNull(m['local_origin_description']),
      );

  Site withMeta(RecordMeta meta) => Site(
        meta: meta,
        name: name,
        companyName: companyName,
        address: address,
        location: location,
        localOriginDescription: localOriginDescription,
      );
}
