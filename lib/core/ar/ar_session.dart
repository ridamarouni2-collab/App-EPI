import 'package:vector_math/vector_math_64.dart';

import '../../models/geo.dart';
import '../../models/map_reference.dart';
import 'ar_scene.dart';

enum ArStep {
  /// Choose ≥ 2 reference points the user can physically reach.
  chooseReferences,

  /// Tap the floor at each chosen reference point, in order.
  align,

  /// Overlay displayed.
  view,

  /// Next floor tap creates a marker (saved as a reference point).
  placeMarker,
}

/// Platform-independent state of an AR session (testable without a device).
class ArSession {
  ArStep step = ArStep.chooseReferences;
  final List<MapReference> selected = [];
  final List<ArAnchorPair> anchors = [];
  ArAlignment? alignment;

  static const minAnchors = 2;

  /// Alignment above this RMS error (m) is flagged as unreliable.
  static const maxGoodRms = 0.25;

  MapReference? get nextReference => anchors.length < selected.length ? selected[anchors.length] : null;

  bool get canStartAlignment => selected.length >= minAnchors;
  bool get canSolve => anchors.length >= minAnchors;
  bool get isReliable => (alignment?.rmsErrorMeters ?? double.infinity) <= maxGoodRms;

  void toggle(MapReference r) {
    if (step != ArStep.chooseReferences) return;
    selected.contains(r) ? selected.remove(r) : selected.add(r);
  }

  void startAlignment() {
    if (!canStartAlignment) throw StateError('Select at least $minAnchors reference points');
    anchors.clear();
    alignment = null;
    step = ArStep.align;
  }

  /// Handles a floor tap; returns the local point of a placed marker.
  RoutePoint? onFloorTap(Vector3 world) {
    switch (step) {
      case ArStep.align:
        final r = nextReference;
        if (r == null) return null;
        anchors.add(ArAnchorPair(r.point, world));
        if (nextReference == null) solve();
        return null;
      case ArStep.placeMarker:
        step = ArStep.view;
        return alignment?.toLocal(world);
      case ArStep.chooseReferences:
      case ArStep.view:
        return null;
    }
  }

  void solve() {
    alignment = ArAlignment.solve(anchors);
    step = ArStep.view;
  }

  void undoAnchor() {
    if (step == ArStep.align && anchors.isNotEmpty) anchors.removeLast();
  }

  void startMarker() {
    if (alignment != null) step = ArStep.placeMarker;
  }

  void reset() {
    step = ArStep.chooseReferences;
    anchors.clear();
    alignment = null;
  }
}
