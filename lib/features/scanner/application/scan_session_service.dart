import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/backend/repository_providers.dart';
import '../../../core/services/location_service.dart';
import '../../../models/app_user.dart';
import '../../../models/record_meta.dart';
import '../../../models/scan_session.dart';
import '../../../repositories/record_repository.dart';
import '../../authentication/application/auth_providers.dart';

final scanSessionServiceProvider = Provider<ScanSessionService>((ref) => ScanSessionService(
      ref.watch(scanSessionsRepositoryProvider),
      ref.watch(locationServiceProvider),
      () => ref.read(currentUserProvider),
    ));

class ScanSessionService {
  ScanSessionService(this._sessions, this._location, this._user, {DateTime Function()? clock})
      : _clock = clock ?? DateTime.now;

  final RecordRepository<ScanSession> _sessions;
  final LocationService _location;
  final AppUser? Function() _user;
  final DateTime Function() _clock;

  static String referenceFor(DateTime t) => 'SCAN-${DateFormat('yyyyMMdd-HHmmss').format(t)}';

  /// Creates an open session. The GPS fix is attempted once; when it fails
  /// the session simply has no position, and [LocationFix.failure] says why.
  Future<(ScanSession, LocationFix)> start({
    required String siteId,
    String? areaDescription,
    String? notes,
  }) async {
    final user = _user() ?? (throw const NotSignedInException());
    final now = _clock();
    final fix = await _location.currentFix();
    final session = await _sessions.create(ScanSession(
      meta: RecordMeta.draft(siteId),
      reference: referenceFor(now),
      inspectorId: user.id,
      inspectorName: user.displayName,
      startedAt: now,
      areaDescription: _clean(areaDescription),
      notes: _clean(notes),
      position: fix.position,
    ));
    return (session, fix);
  }

  Future<ScanSession> close(ScanSession session) => _sessions.update(
        session.copyWith(status: ScanSessionStatus.closed, endedAt: _clock()),
      );

  static String? _clean(String? v) => (v == null || v.trim().isEmpty) ? null : v.trim();
}
