import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../core/services/location_service.dart';
import '../models/firestore_fields.dart';
import '../models/geo.dart';
import '../models/scan_image.dart';

/// A capture waiting to be uploaded. Everything needed to record it later is
/// stored with it (capture time and GPS fix are never re-taken on resume).
class PendingCapture {
  const PendingCapture({
    required this.id,
    required this.siteId,
    required this.sessionId,
    required this.contentType,
    required this.capturedAt,
    required this.source,
    this.position,
    this.locationFailure,
  });

  final String id;
  final String siteId;
  final String sessionId;
  final String contentType;
  final DateTime capturedAt;
  final CaptureSource source;
  final GeoPosition? position;
  final LocationFailure? locationFailure;

  Map<String, Object?> toJson() => {
    'id': id,
    'site_id': siteId,
    'session_id': sessionId,
    'content_type': contentType,
    'captured_at': capturedAt.toUtc().toIso8601String(),
    'source': source.name,
    'position': position?.toMap(),
    'location_failure': locationFailure?.name,
  };

  static PendingCapture? fromJson(Map<String, Object?> m) {
    final at = DateTime.tryParse(Fields.string(m['captured_at']));
    if (at == null) return null;
    return PendingCapture(
      id: Fields.string(m['id']),
      siteId: Fields.string(m['site_id']),
      sessionId: Fields.string(m['session_id']),
      contentType: Fields.string(m['content_type']),
      capturedAt: at.toLocal(),
      source: CaptureSource.values.firstWhere(
        (s) => s.name == m['source'],
        orElse: () => CaptureSource.camera,
      ),
      position: GeoPosition.fromMap(m['position']),
      locationFailure: LocationFailure.values
          .where((f) => f.name == m['location_failure'])
          .firstOrNull,
    );
  }
}

abstract class PendingCaptureStore {
  Future<void> save(PendingCapture c, Uint8List bytes);
  Future<void> remove(String id);
  Future<List<PendingCapture>> list();
  Future<Uint8List?> bytes(String id);
}

class InMemoryPendingCaptureStore implements PendingCaptureStore {
  final Map<String, (PendingCapture, Uint8List)> _items = {};

  @override
  Future<void> save(PendingCapture c, Uint8List bytes) async =>
      _items[c.id] = (c, bytes);
  @override
  Future<void> remove(String id) async => _items.remove(id);
  @override
  Future<List<PendingCapture>> list() async =>
      _items.values.map((e) => e.$1).toList()
        ..sort((a, b) => a.capturedAt.compareTo(b.capturedAt));
  @override
  Future<Uint8List?> bytes(String id) async => _items[id]?.$2;
}

/// Files in the app's private storage: `<id>.bin` (media) + `<id>.json`
/// (metadata, written last so a crash never leaves metadata without data).
class FilePendingCaptureStore implements PendingCaptureStore {
  FilePendingCaptureStore(this._dir);

  final Future<Directory> Function() _dir;

  Future<Directory> _root() async {
    final d = await _dir();
    if (!await d.exists()) await d.create(recursive: true);
    return d;
  }

  String _safe(String id) => id.replaceAll(RegExp('[^A-Za-z0-9_-]'), '_');

  @override
  Future<void> save(PendingCapture c, Uint8List bytes) async {
    final d = await _root();
    await File('${d.path}/${_safe(c.id)}.bin').writeAsBytes(bytes, flush: true);
    await File('${d.path}/${_safe(c.id)}.json')
        .writeAsString(jsonEncode(c.toJson()), flush: true);
  }

  @override
  Future<void> remove(String id) async {
    final d = await _root();
    for (final ext in ['json', 'bin']) {
      final f = File('${d.path}/${_safe(id)}.$ext');
      if (await f.exists()) await f.delete();
    }
  }

  @override
  Future<List<PendingCapture>> list() async {
    final d = await _root();
    final out = <PendingCapture>[];
    await for (final e in d.list()) {
      if (e is! File || !e.path.endsWith('.json')) continue;
      try {
        final c = PendingCapture.fromJson(
          (jsonDecode(await e.readAsString()) as Map).cast<String, Object?>(),
        );
        if (c != null &&
            await File(e.path.replaceAll(RegExp(r'\.json$'), '.bin')).exists()) {
          out.add(c);
        }
      } catch (_) {
        // Unreadable metadata: left on disk for diagnosis, not uploaded.
      }
    }
    return out..sort((a, b) => a.capturedAt.compareTo(b.capturedAt));
  }

  @override
  Future<Uint8List?> bytes(String id) async {
    final f = File('${(await _root()).path}/${_safe(id)}.bin');
    return await f.exists() ? f.readAsBytes() : null;
  }
}
