import 'package:arkit_plugin/arkit_plugin.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vector_math/vector_math_64.dart' show Vector3;

import '../../../app/theme.dart';
import '../../../core/ar/ar_scene.dart';

Color arColor(ArOverlayKind k) => switch (k) {
      ArOverlayKind.estimated => AppColors.orange,
      ArOverlayKind.documented => AppColors.documentedBlue,
      ArOverlayKind.verified => AppColors.green,
      ArOverlayKind.risk => AppColors.red,
    };

/// iOS ARKit view: horizontal plane detection, floor taps reported in world
/// coordinates, overlay tubes rendered as SceneKit cylinders.
/// Only positioning: nothing here detects anything under the floor.
class ArkitOverlayView extends StatefulWidget {
  const ArkitOverlayView({super.key, required this.scene, required this.anchors, required this.onFloorTap});

  final ArScene? scene;
  final List<Vector3> anchors;
  final ValueChanged<Vector3> onFloorTap;

  @override
  State<ArkitOverlayView> createState() => _ArkitOverlayViewState();
}

class _ArkitOverlayViewState extends State<ArkitOverlayView> {
  ARKitController? _c;
  final List<String> _nodes = [];

  @override
  void didUpdateWidget(ArkitOverlayView old) {
    super.didUpdateWidget(old);
    if (old.scene != widget.scene || old.anchors.length != widget.anchors.length) _render();
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  void _onCreated(ARKitController c) {
    _c = c;
    c.onARTap = (hits) {
      final hit = hits.where((h) => h.type == ARKitHitTestResultType.existingPlaneUsingExtent).firstOrNull ??
          hits.where((h) => h.type == ARKitHitTestResultType.estimatedHorizontalPlane).firstOrNull;
      if (hit == null) return;
      final t = hit.worldTransform.getColumn(3);
      widget.onFloorTap(Vector3(t.x, t.y, t.z));
    };
    _render();
  }

  Future<void> _render() async {
    final c = _c;
    if (c == null) return;
    for (final n in _nodes) {
      await c.remove(n);
    }
    _nodes.clear();
    for (final a in widget.anchors) {
      final node = ARKitNode(
        geometry: ARKitSphere(radius: 0.04, materials: [ARKitMaterial(diffuse: ARKitMaterialProperty.color(Colors.white))]),
        position: a,
      );
      await c.add(node);
      _nodes.add(node.name);
    }
    for (final t in widget.scene?.tubes ?? const <ArTube>[]) {
      final node = ARKitNode(
        geometry: ARKitCylinder(
          radius: t.radius,
          height: t.length,
          materials: [ARKitMaterial(diffuse: ARKitMaterialProperty.color(arColor(t.kind)))],
        ),
        transformation: t.transform,
      );
      await c.add(node);
      _nodes.add(node.name);
      if (t.label != null) {
        final label = ARKitNode(
          geometry: ARKitText(
            text: t.label!,
            extrusionDepth: 0.5,
            materials: [ARKitMaterial(diffuse: ARKitMaterialProperty.color(arColor(t.kind)))],
          ),
          position: t.from + Vector3(0, 0.08, 0),
          scale: Vector3.all(0.006),
        );
        await c.add(label);
        _nodes.add(label.name);
      }
    }
  }

  @override
  Widget build(BuildContext context) => ARKitSceneView(
        planeDetection: ARPlaneDetection.horizontal,
        enableTapRecognizer: true,
        onARKitViewCreated: _onCreated,
      );
}
