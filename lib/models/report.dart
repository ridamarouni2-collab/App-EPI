import 'firestore_fields.dart';
import 'record_meta.dart';

enum ReportStatus { generated, signed }

/// Metadata of a generated PDF report (the PDF itself is in Storage).
class Report implements SiteRecord {
  const Report({
    required this.meta,
    required this.reference,
    required this.inspectionId,
    required this.storagePath,
    required this.sha256,
    this.status = ReportStatus.generated,
    this.authorName = '',
    this.periodFrom,
    this.periodTo,
    this.sizeBytes = 0,
    this.language = 'fr',
  });

  @override
  final RecordMeta meta;
  final String reference;
  final String inspectionId;
  final String storagePath;
  final String sha256;
  final ReportStatus status;
  final String authorName;
  final DateTime? periodFrom;
  final DateTime? periodTo;
  final int sizeBytes;
  final String language;

  @override
  String get auditLabel => reference;

  @override
  List<String> validate() => [
    if (reference.trim().isEmpty) 'reference_required',
    if (inspectionId.isEmpty) 'inspection_required',
    if (!RegExp(r'^[a-f0-9]{64}$').hasMatch(sha256)) 'invalid_sha256',
  ];

  @override
  Map<String, Object?> toFields() => {
    'reference': reference,
    'inspection_id': inspectionId,
    'storage_path': storagePath,
    'sha256': sha256,
    'status': Fields.enumWire(status),
    'author_name': authorName,
    'period_from': Fields.timestamp(periodFrom),
    'period_to': Fields.timestamp(periodTo),
    'size_bytes': sizeBytes,
    'language': language,
  };

  factory Report.fromMap(String id, Map<String, Object?> m) => Report(
    meta: RecordMeta.fromMap(id, m),
    reference: Fields.string(m['reference']),
    inspectionId: Fields.string(m['inspection_id']),
    storagePath: Fields.string(m['storage_path']),
    sha256: Fields.string(m['sha256']),
    status: Fields.enumFrom(
      ReportStatus.values,
      m['status'],
      ReportStatus.generated,
    ),
    authorName: Fields.string(m['author_name']),
    periodFrom: Fields.date(m['period_from']),
    periodTo: Fields.date(m['period_to']),
    sizeBytes: Fields.integer(m['size_bytes']),
    language: Fields.string(m['language'], 'fr'),
  );
}
