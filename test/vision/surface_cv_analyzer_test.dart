import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:underground_scan_ai/core/vision/surface_cv_analyzer.dart';
import 'package:underground_scan_ai/core/vision/visual_analyzer.dart';
import 'package:underground_scan_ai/models/ai_observation.dart';

/// Grey concrete with deterministic grain, speckles and optional lighting gradient.
img.Image concrete({int w = 400, int h = 300, int seed = 1, bool gradient = false}) {
  final r = math.Random(seed);
  final im = img.Image(width: w, height: h);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      var v = 150 + r.nextInt(25) - 12;
      if (gradient) v += ((x / w) * 60 - 30).round();
      if (r.nextDouble() < 0.004) v -= 35; // aggregate speckles
      final c = v.clamp(0, 255);
      im.setPixelRgb(x, y, c, c - 2, c - 5);
    }
  }
  return im;
}

Uint8List png(img.Image im) => Uint8List.fromList(img.encodePng(im));

List<Detection> run(img.Image im) {
  final out = SurfaceCvAnalyzer.analyzeEncoded(png(im));
  expect(out.error, isNull);
  return out.detections;
}

Iterable<Detection> ofKind(List<Detection> d, VisualIndicator k) => d.where((x) => x.indicator == k);

bool inBox(NormRect box, double x, double y) =>
    x >= box.x - 0.02 && x <= box.x + box.w + 0.02 && y >= box.y - 0.02 && y <= box.y + box.h + 0.02;

void main() {
  group('no false positives', () {
    test('plain textured concrete gives no finding', () {
      for (final seed in [1, 2, 3]) {
        expect(run(concrete(seed: seed)), isEmpty, reason: 'seed $seed');
      }
    });

    test('uneven lighting alone gives no finding', () {
      expect(run(concrete(gradient: true)), isEmpty);
    });
  });

  test('yellow painted marking is proposed with its colour', () {
    final im = concrete();
    img.fillRect(im, x1: 60, y1: 140, x2: 340, y2: 156, color: img.ColorRgb8(235, 200, 30));
    final m = ofKind(run(im), VisualIndicator.surfaceMarking).toList();
    expect(m, hasLength(1));
    expect(m.single.details['colour'], 'yellow');
    expect(inBox(m.single.box, 0.5, 0.49), isTrue);
    expect(m.single.score, inInclusiveRange(0.35, 0.70));
  });

  test('thin dark line is proposed as crack or joint', () {
    final im = concrete();
    var x = 40.0, y = 60.0;
    final rnd = math.Random(7);
    while (x < 360) {
      final nx = x + 12, ny = y + 6 + rnd.nextInt(7) - 3;
      img.drawLine(im, x1: x.round(), y1: y.round(), x2: nx.round(), y2: ny.round(),
          color: img.ColorRgb8(70, 68, 66), thickness: 2);
      x = nx;
      y = ny;
    }
    final c = ofKind(run(im), VisualIndicator.surfaceCrack).toList();
    expect(c, isNotEmpty);
    expect(c.first.box.w, greaterThan(0.5));
    expect(c.first.score, lessThanOrEqualTo(0.55));
    expect(ofKind(run(im), VisualIndicator.waterStain), isEmpty);
  });

  test('dark diffuse patch is proposed as possible water stain', () {
    final im = concrete();
    final rnd = math.Random(3);
    for (var y = 0; y < im.height; y++) {
      for (var x = 0; x < im.width; x++) {
        final dx = (x - 250) / 70, dy = (y - 150) / 45;
        if (dx * dx + dy * dy < 1) {
          final p = im.getPixel(x, y);
          final v = (p.r - 45 + rnd.nextInt(6)).clamp(0, 255);
          im.setPixelRgb(x, y, v, v, v + 2);
        }
      }
    }
    final s = ofKind(run(im), VisualIndicator.waterStain).toList();
    expect(s, hasLength(1));
    expect(inBox(s.single.box, 0.625, 0.5), isTrue);
    expect(s.single.score, lessThanOrEqualTo(0.60));
  });

  test('circular outline is proposed as possible round cover', () {
    final im = concrete();
    img.fillCircle(im, x: 200, y: 150, radius: 70, color: img.ColorRgb8(105, 100, 95));
    img.drawCircle(im, x: 200, y: 150, radius: 70, color: img.ColorRgb8(40, 40, 40));
    img.drawCircle(im, x: 200, y: 150, radius: 71, color: img.ColorRgb8(40, 40, 40));
    final c = ofKind(run(im), VisualIndicator.inspectionCover).toList();
    expect(c, isNotEmpty);
    final b = c.first.box;
    expect((b.x + b.w / 2 - 0.5).abs(), lessThan(0.05));
    expect((b.y + b.h / 2 - 0.5).abs(), lessThan(0.06));
    expect(b.w, closeTo(140 / 400, 0.06));
    expect(c.first.score, lessThanOrEqualTo(0.65));
  });

  test('scores never exceed the heuristic caps', () {
    final im = concrete();
    img.fillRect(im, x1: 10, y1: 10, x2: 390, y2: 290, color: img.ColorRgb8(255, 0, 0));
    for (final d in run(im)) {
      expect(d.score, lessThanOrEqualTo(0.70));
    }
  });

  test('boxes are normalized independently of the photo resolution', () {
    final small = concrete(w: 400, h: 300);
    final big = concrete(w: 1600, h: 1200);
    img.fillRect(small, x1: 100, y1: 75, x2: 140, y2: 225, color: img.ColorRgb8(30, 90, 230));
    img.fillRect(big, x1: 400, y1: 300, x2: 560, y2: 900, color: img.ColorRgb8(30, 90, 230));
    final a = ofKind(run(small), VisualIndicator.surfaceMarking).single.box;
    final out = SurfaceCvAnalyzer.analyzeEncoded(png(big));
    expect(out.analyzedWidth, SurfaceCvAnalyzer.maxSide);
    final b = ofKind(out.detections, VisualIndicator.surfaceMarking).single.box;
    expect(b.x, closeTo(a.x, 0.02));
    expect(b.h, closeTo(a.h, 0.02));
    expect(ofKind(out.detections, VisualIndicator.surfaceMarking).single.details['colour'], 'blue');
  });

  test('unreadable or tiny images are reported, not analysed', () {
    expect(SurfaceCvAnalyzer.analyzeEncoded(Uint8List.fromList([1, 2, 3])).error, AnalysisError.unsupportedFormat);
    expect(SurfaceCvAnalyzer.analyzeEncoded(png(img.Image(width: 20, height: 20))).error, AnalysisError.imageTooSmall);
  });

  test('analyzer declares itself heuristic and uncalibrated', () {
    const a = SurfaceCvAnalyzer();
    expect(a.info.kind, AnalyzerKind.heuristic);
    expect(a.info.calibrated, isFalse);
    expect(a.info.indicators, isNot(contains(VisualIndicator.pipeAccessPoint)));
  });

  group('regressions found on a real camera frame', () {
    test('a saturated floor colour (epoxy) is not a marking, a stripe on it is', () {
      final im = img.Image(width: 400, height: 300);
      img.fill(im, color: img.ColorRgb8(20, 140, 40)); // green epoxy floor
      img.fillRect(im, x1: 50, y1: 120, x2: 350, y2: 135, color: img.ColorRgb8(240, 210, 20));
      final m = ofKind(run(im), VisualIndicator.surfaceMarking).toList();
      expect(m, hasLength(1));
      expect(m.single.details['colour'], 'yellow');
      expect(m.single.box.w, lessThan(0.9));
    });

    test('a large disc with a wedge gives one circle at its true size', () {
      final im = concrete();
      img.fillCircle(im, x: 200, y: 150, radius: 80, color: img.ColorRgb8(95, 95, 95));
      // wedge cut towards the left, like the frame that revealed the bug
      for (var t = 0; t < 30; t++) {
        img.drawLine(im, x1: 200, y1: 150, x2: 120, y2: 150 - t, color: img.ColorRgb8(150, 148, 145), thickness: 2);
      }
      final c = ofKind(run(im), VisualIndicator.inspectionCover).toList();
      expect(c, isNotEmpty);
      expect(c.first.box.w, closeTo(160 / 400, 0.07), reason: 'not a tiny ring at the wedge tip');
      expect(c.where((d) => d.box.w < 0.15), isEmpty);
    });
  });
}
