import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show compute;
import 'package:image/image.dart' as img;

import '../../models/ai_observation.dart';
import 'visual_analyzer.dart';

/// Classical computer-vision analyzer (no trained weights).
///
/// It proposes four kinds of *visible* indicators that can be measured from
/// pixels: painted markings, thin dark lines (crack or joint), dark diffuse
/// patches (possible moisture) and circular outlines (possible round cover).
/// Scores are heuristic and capped well below certainty.
class SurfaceCvAnalyzer implements VisualAnalyzer {
  const SurfaceCvAnalyzer();

  static const maxSide = 320;

  @override
  AnalyzerInfo get info => const AnalyzerInfo(
        id: 'surface-cv',
        version: '1.0.0',
        kind: AnalyzerKind.heuristic,
        calibrated: false,
        indicators: {
          VisualIndicator.surfaceMarking,
          VisualIndicator.surfaceCrack,
          VisualIndicator.waterStain,
          VisualIndicator.inspectionCover,
        },
      );

  @override
  Future<AnalysisOutcome> analyze(Uint8List encodedImage) => compute(analyzeEncoded, encodedImage);

  /// Synchronous entry point (runs in a background isolate on devices).
  static AnalysisOutcome analyzeEncoded(Uint8List bytes) {
    img.Image? decoded;
    try {
      decoded = img.decodeImage(bytes);
    } catch (_) {
      decoded = null;
    }
    if (decoded == null) {
      return const AnalysisOutcome(detections: [], error: AnalysisError.unsupportedFormat);
    }
    if (decoded.width < 48 || decoded.height < 48) {
      return const AnalysisOutcome(detections: [], error: AnalysisError.imageTooSmall);
    }
    final longest = math.max(decoded.width, decoded.height);
    final image = longest > maxSide
        ? img.copyResize(decoded,
            width: decoded.width >= decoded.height ? maxSide : null,
            height: decoded.height > decoded.width ? maxSide : null,
            interpolation: img.Interpolation.average)
        : decoded;
    final raster = Raster.fromImage(image);
    return AnalysisOutcome(
      detections: analyzeRaster(raster),
      analyzedWidth: raster.w,
      analyzedHeight: raster.h,
    );
  }

  static List<Detection> analyzeRaster(Raster r) {
    final results = <Detection>[
      ..._markings(r),
      ..._darkFeatures(r),
      ..._circles(r),
    ]..sort((a, b) => b.score.compareTo(a.score));
    return results.take(12).toList();
  }

  // ---------------------------------------------------------------- markings
  /// Painted markings: saturated regions, segmented per colour family so a
  /// stripe on a coloured (e.g. epoxy) floor stays separate from the floor.
  /// A colour covering a large part of the photo is the floor itself.
  static List<Detection> _markings(Raster r) {
    final minArea = math.max(30, (0.003 * r.n).round());
    final out = <Detection>[];
    for (final family in const ['red', 'orange', 'yellow', 'green', 'blue', 'purple']) {
      final mask = Uint8List(r.n);
      var any = false;
      for (var i = 0; i < r.n; i++) {
        if (r.sat[i] >= 0.40 && r.val[i] >= 0.30 && r.chroma[i] >= 50 && colourName(r.hue[i]) == family) {
          mask[i] = 1;
          any = true;
        }
      }
      if (!any) continue;
      for (final c in components(mask, r.w, r.h)) {
        if (c.area < minArea) continue;
        final areaFrac = c.area / r.n;
        if (areaFrac > maxMarkingFraction) continue; // floor colour, not a marking
        var s = 0.0, hx = 0.0, hy = 0.0;
        for (final i in c.pixels) {
          s += r.sat[i];
          final a = r.hue[i] * math.pi / 180;
          hx += math.cos(a);
          hy += math.sin(a);
        }
        final meanS = s / c.area;
        final hue = (math.atan2(hy, hx) * 180 / math.pi + 360) % 360;
        final score = math.min(0.70, 0.35 + 0.25 * ((meanS - 0.4) / 0.6).clamp(0, 1) + 0.10 * math.min(areaFrac / 0.03, 1));
        out.add(Detection(
          indicator: VisualIndicator.surfaceMarking,
          box: c.box(r.w, r.h),
          score: score,
          details: {'hue_deg': hue.round(), 'colour': family, 'area_pct': _pct(areaFrac)},
        ));
      }
    }
    return out;
  }

  static const maxMarkingFraction = 0.35;

  static String colourName(double hue) {
    if (hue < 15 || hue >= 345) return 'red';
    if (hue < 40) return 'orange';
    if (hue < 70) return 'yellow';
    if (hue < 170) return 'green';
    if (hue < 260) return 'blue';
    return 'purple';
  }

  // ------------------------------------------------- cracks & water stains
  /// Pixels darker than their local background by more than the concrete's
  /// own texture explains. Returns the mask and the darkness depth.
  static (Uint8List, Float32List) _darkMask(Raster r, int radius, double thr) {
    final bg = r.localMean(radius);
    final mask = Uint8List(r.n);
    final depth = Float32List(r.n);
    for (var i = 0; i < r.n; i++) {
      final d = bg[i] - r.lum[i];
      if (d >= thr && r.sat[i] < 0.35) {
        mask[i] = 1;
        depth[i] = d;
      }
    }
    return (mask, depth);
  }

  static List<Detection> _darkFeatures(Raster r) {
    final thr = math.max(18.0, 3 * r.lumMad);
    final out = <Detection>[];

    // Fine scale: thin elongated lines.
    final (fine, fineDepth) = _darkMask(r, math.max(4, r.maxDim ~/ 10), thr);
    for (final c in components(fine, r.w, r.h)) {
      if (c.area < 12) continue;
      final bw = c.maxX - c.minX + 1, bh = c.maxY - c.minY + 1;
      final diag = math.sqrt(bw * bw + bh * bh);
      final width = c.area / diag;
      var dsum = 0.0;
      for (final i in c.pixels) {
        dsum += fineDepth[i];
      }
      final contrast = dsum / c.area;
      if (diag >= 0.15 * r.maxDim && width <= math.max(2.5, 0.03 * r.maxDim)) {
        final score = math.min(0.55,
            0.30 + 0.15 * math.min(diag / (0.5 * r.maxDim), 1) + 0.10 * math.min((contrast - thr) / thr, 1));
        out.add(Detection(
          indicator: VisualIndicator.surfaceCrack,
          box: c.box(r.w, r.h),
          score: score,
          details: {'length_pct': _pct(diag / r.maxDim), 'mean_width_px': width.toStringAsFixed(1), 'contrast': contrast.round()},
        ));
      }
    }

    // Coarse scale: large diffuse patches (the window must exceed the patch).
    final (coarse, coarseDepth) = _darkMask(r, math.max(8, r.maxDim ~/ 3), thr);
    for (final c in components(coarse, r.w, r.h)) {
      final bw = c.maxX - c.minX + 1, bh = c.maxY - c.minY + 1;
      final fill = c.area / (bw * bh);
      if (c.area >= 0.012 * r.n && math.min(bw, bh) >= 0.05 * r.maxDim && fill >= 0.3) {
        var dsum = 0.0;
        for (final i in c.pixels) {
          dsum += coarseDepth[i];
        }
        final contrast = dsum / c.area;
        final score = math.min(0.60,
            0.30 + 0.20 * math.min((contrast - thr) / 40, 1).clamp(0, 1) + 0.10 * math.min(c.area / r.n / 0.1, 1));
        out.add(Detection(
          indicator: VisualIndicator.waterStain,
          box: c.box(r.w, r.h),
          score: score,
          details: {'area_pct': _pct(c.area / r.n), 'contrast': contrast.round()},
        ));
      }
    }
    return out;
  }

  // ---------------------------------------------------------------- circles
  static List<Detection> _circles(Raster r) {
    final smooth = r.localMean(1, source: r.lum);
    final gx = Float32List(r.n), gy = Float32List(r.n), mag = Float32List(r.n);
    for (var y = 1; y < r.h - 1; y++) {
      for (var x = 1; x < r.w - 1; x++) {
        double p(int dx, int dy) => smooth[(y + dy) * r.w + x + dx];
        final sx = (p(1, -1) + 2 * p(1, 0) + p(1, 1)) - (p(-1, -1) + 2 * p(-1, 0) + p(-1, 1));
        final sy = (p(-1, 1) + 2 * p(0, 1) + p(1, 1)) - (p(-1, -1) + 2 * p(0, -1) + p(1, -1));
        final i = y * r.w + x;
        gx[i] = sx;
        gy[i] = sy;
        mag[i] = math.sqrt(sx * sx + sy * sy);
      }
    }
    final sorted = Float32List.fromList(mag)..sort();
    final edgeThr = math.max(80.0, sorted[(sorted.length * 0.92).floor()]);
    final edges = <int>[];
    final isEdge = Uint8List(r.n);
    for (var i = 0; i < r.n; i++) {
      if (mag[i] >= edgeThr) {
        edges.add(i);
        isEdge[i] = 1;
      }
    }
    if (edges.length < 40) return const [];

    final minDim = math.min(r.w, r.h);
    final rMin = math.max(8, (0.06 * minDim).round());
    final rMax = (0.40 * minDim).round();
    const cell = 2;
    final aw = (r.w / cell).ceil(), ah = (r.h / cell).ceil();
    final acc = Int32List(aw * ah);
    final candidates = <_Circle>[];

    for (var rad = rMin; rad <= rMax; rad++) {
      acc.fillRange(0, acc.length, 0);
      for (final i in edges) {
        final x = i % r.w, y = i ~/ r.w;
        final m = mag[i];
        final ux = gx[i] / m, uy = gy[i] / m;
        for (final sgn in const [1, -1]) {
          final cx = (x + sgn * rad * ux).round(), cy = (y + sgn * rad * uy).round();
          if (cx < 0 || cy < 0 || cx >= r.w || cy >= r.h) continue;
          acc[(cy ~/ cell) * aw + cx ~/ cell]++;
        }
      }
      // Gradient-direction noise spreads votes: pool them over 3x3 cells.
      var best = 0, bestIdx = -1;
      for (var cy = 1; cy < ah - 1; cy++) {
        for (var cx = 1; cx < aw - 1; cx++) {
          final k = cy * aw + cx;
          if (acc[k] == 0) continue;
          final sum = acc[k - aw - 1] + acc[k - aw] + acc[k - aw + 1] + acc[k - 1] + acc[k] + acc[k + 1] +
              acc[k + aw - 1] + acc[k + aw] + acc[k + aw + 1];
          if (sum > best) {
            best = sum;
            bestIdx = k;
          }
        }
      }
      // Loose pre-filter only; the ring check below is the real test.
      if (bestIdx < 0 || best < math.max(20, 0.15 * 2 * math.pi * rad)) continue;
      var wx = 0.0, wy = 0.0, wsum = 0;
      for (var dy = -1; dy <= 1; dy++) {
        for (var dx = -1; dx <= 1; dx++) {
          final k = bestIdx + dy * aw + dx;
          wx += acc[k] * ((k % aw) * cell + cell / 2);
          wy += acc[k] * ((k ~/ aw) * cell + cell / 2);
          wsum += acc[k];
        }
      }
      final cx = wx / wsum, cy = wy / wsum;
      final ring = _ringSupport(isEdge, gx, gy, mag, r.w, r.h, cx, cy, rad.toDouble());
      if (ring >= 0.6) candidates.add(_Circle(cx, cy, rad.toDouble(), ring));
    }

    candidates.sort((a, b) => b.ring.compareTo(a.ring));
    final kept = <_Circle>[];
    for (final c in candidates) {
      final dup = kept.any((k) =>
          math.sqrt(math.pow(k.x - c.x, 2) + math.pow(k.y - c.y, 2)) < math.max(k.r, c.r) * 0.5);
      if (!dup) kept.add(c);
      if (kept.length == 3) break;
    }
    return [
      for (final c in kept)
        Detection(
          indicator: VisualIndicator.inspectionCover,
          box: _clampRect((c.x - c.r) / r.w, (c.y - c.r) / r.h, 2 * c.r / r.w, 2 * c.r / r.h),
          score: math.min(0.65, 0.30 + 0.35 * ((c.ring - 0.6) / 0.4).clamp(0, 1)),
          details: {'radius_pct': _pct(c.r / minDim), 'ring_support_pct': _pct(c.ring)},
        ),
    ];
  }

  /// Fraction of 72 points on the circle that lie within 1 px of an edge
  /// whose gradient is radial (|cos| >= 0.85): a true circular outline, not
  /// just edges that happen to cross the ring.
  static double _ringSupport(Uint8List isEdge, Float32List gx, Float32List gy, Float32List mag, int w, int h,
      double cx, double cy, double rad) {
    var hit = 0;
    const samples = 72;
    for (var k = 0; k < samples; k++) {
      final a = 2 * math.pi * k / samples;
      final ca = math.cos(a), sa = math.sin(a);
      final px = (cx + rad * ca).round(), py = (cy + rad * sa).round();
      var found = false;
      for (var dy = -1; dy <= 1 && !found; dy++) {
        for (var dx = -1; dx <= 1 && !found; dx++) {
          final x = px + dx, y = py + dy;
          if (x < 0 || y < 0 || x >= w || y >= h) continue;
          final i = y * w + x;
          if (isEdge[i] == 1 && ((gx[i] * ca + gy[i] * sa) / mag[i]).abs() >= 0.85) found = true;
        }
      }
      if (found) hit++;
    }
    return hit / samples;
  }

  static NormRect _clampRect(double x, double y, double w, double h) {
    final x0 = x.clamp(0.0, 1.0), y0 = y.clamp(0.0, 1.0);
    final x1 = (x + w).clamp(0.0, 1.0), y1 = (y + h).clamp(0.0, 1.0);
    return NormRect(x0, y0, math.max(0.001, x1 - x0), math.max(0.001, y1 - y0));
  }

  static int _pct(double v) => (v * 100).round();
}

class _Circle {
  _Circle(this.x, this.y, this.r, this.ring);
  final double x, y, r, ring;
}

/// Per-pixel channels of the analysed (downscaled) image.
class Raster {
  Raster(this.w, this.h, this.lum, this.sat, this.val, this.hue, this.chroma) : n = w * h {
    final hist = List<int>.filled(256, 0);
    for (final l in lum) {
      hist[l.round().clamp(0, 255)]++;
    }
    lumMedian = _median(hist, n).toDouble();
    final dev = List<int>.filled(256, 0);
    for (final l in lum) {
      dev[(l - lumMedian).abs().round().clamp(0, 255)]++;
    }
    lumMad = _median(dev, n).toDouble();
  }

  factory Raster.fromImage(img.Image image) {
    final w = image.width, h = image.height, n = w * h;
    final lum = Float32List(n), sat = Float32List(n), val = Float32List(n), hue = Float32List(n), chroma = Float32List(n);
    var i = 0;
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++, i++) {
        final p = image.getPixel(x, y);
        final rr = p.r.toDouble() * 255 / p.maxChannelValue,
            gg = p.g.toDouble() * 255 / p.maxChannelValue,
            bb = p.b.toDouble() * 255 / p.maxChannelValue;
        final mx = math.max(rr, math.max(gg, bb)), mn = math.min(rr, math.min(gg, bb));
        final c = mx - mn;
        lum[i] = 0.299 * rr + 0.587 * gg + 0.114 * bb;
        val[i] = mx / 255;
        sat[i] = mx == 0 ? 0 : c / mx;
        chroma[i] = c;
        double hh;
        if (c == 0) {
          hh = 0;
        } else if (mx == rr) {
          hh = 60 * (((gg - bb) / c) % 6);
        } else if (mx == gg) {
          hh = 60 * ((bb - rr) / c + 2);
        } else {
          hh = 60 * ((rr - gg) / c + 4);
        }
        hue[i] = (hh + 360) % 360;
      }
    }
    return Raster(w, h, lum, sat, val, hue, chroma);
  }

  final int w, h, n;
  final Float32List lum, sat, val, hue, chroma;
  late final double lumMedian;
  late final double lumMad;

  int get maxDim => math.max(w, h);

  static int _median(List<int> hist, int total) {
    var acc = 0;
    for (var v = 0; v < hist.length; v++) {
      acc += hist[v];
      if (acc * 2 >= total) return v;
    }
    return hist.length - 1;
  }

  /// Box-filter mean of [source] (default: luminance) with the given radius.
  Float32List localMean(int radius, {Float32List? source}) {
    final src = source ?? lum;
    final integ = Float64List((w + 1) * (h + 1));
    for (var y = 0; y < h; y++) {
      var row = 0.0;
      for (var x = 0; x < w; x++) {
        row += src[y * w + x];
        integ[(y + 1) * (w + 1) + x + 1] = integ[y * (w + 1) + x + 1] + row;
      }
    }
    final out = Float32List(n);
    for (var y = 0; y < h; y++) {
      final y0 = math.max(0, y - radius), y1 = math.min(h, y + radius + 1);
      for (var x = 0; x < w; x++) {
        final x0 = math.max(0, x - radius), x1 = math.min(w, x + radius + 1);
        final s = integ[y1 * (w + 1) + x1] - integ[y0 * (w + 1) + x1] - integ[y1 * (w + 1) + x0] + integ[y0 * (w + 1) + x0];
        out[y * w + x] = s / ((x1 - x0) * (y1 - y0));
      }
    }
    return out;
  }
}

class Component {
  Component(this.pixels, this.minX, this.minY, this.maxX, this.maxY);
  final List<int> pixels;
  final int minX, minY, maxX, maxY;
  int get area => pixels.length;

  NormRect box(int w, int h) =>
      NormRect(minX / w, minY / h, (maxX - minX + 1) / w, (maxY - minY + 1) / h);
}

/// 8-connected components of a binary mask.
List<Component> components(Uint8List mask, int w, int h) {
  final seen = Uint8List(mask.length);
  final out = <Component>[];
  final stack = <int>[];
  for (var start = 0; start < mask.length; start++) {
    if (mask[start] == 0 || seen[start] == 1) continue;
    final pixels = <int>[];
    var minX = w, minY = h, maxX = 0, maxY = 0;
    stack.add(start);
    seen[start] = 1;
    while (stack.isNotEmpty) {
      final i = stack.removeLast();
      pixels.add(i);
      final x = i % w, y = i ~/ w;
      if (x < minX) minX = x;
      if (x > maxX) maxX = x;
      if (y < minY) minY = y;
      if (y > maxY) maxY = y;
      for (var dy = -1; dy <= 1; dy++) {
        final ny = y + dy;
        if (ny < 0 || ny >= h) continue;
        for (var dx = -1; dx <= 1; dx++) {
          final nx = x + dx;
          if (nx < 0 || nx >= w) continue;
          final j = ny * w + nx;
          if (mask[j] == 1 && seen[j] == 0) {
            seen[j] = 1;
            stack.add(j);
          }
        }
      }
    }
    out.add(Component(pixels, minX, minY, maxX, maxY));
  }
  return out;
}
