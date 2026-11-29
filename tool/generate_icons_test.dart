// Renders the app icons from the logo painter.
// Run: flutter test tool/generate_icons_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:underground_scan_ai/core/widgets/app_logo.dart';

Future<img.Image> render(CustomPainter p, int size) async {
  final rec = ui.PictureRecorder();
  p.paint(Canvas(rec), Size(size.toDouble(), size.toDouble()));
  final image = await rec.endRecording().toImage(size, size);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  return img.decodePng(data!.buffer.asUint8List())!;
}

void write(String path, img.Image master, int size, {bool opaque = false}) {
  var out = img.copyResize(master, width: size, height: size, interpolation: img.Interpolation.average);
  if (opaque) out = out.convert(numChannels: 3); // App Store: no alpha channel
  File(path).writeAsBytesSync(img.encodePng(out));
}

void main() {
  testWidgets('generate icons', (tester) async {
    await tester.runAsync(() async {
      final square = await render(LogoPainter(null, fullBleed: true, inset: 0.9), 1024);
      final maskable = await render(LogoPainter(null, fullBleed: true, inset: 0.72), 1024);
      final rounded = await render(LogoPainter(null), 1024);

      // Android launcher icons (legacy, rounded badge).
      for (final (dir, s) in [('mdpi', 48), ('hdpi', 72), ('xhdpi', 96), ('xxhdpi', 144), ('xxxhdpi', 192)]) {
        write('android/app/src/main/res/mipmap-$dir/ic_launcher.png', rounded, s);
      }
      // iOS: square, opaque, iOS applies the mask.
      const ios = 'ios/Runner/Assets.xcassets/AppIcon.appiconset';
      for (final (name, px) in [
        ('20x20@1x', 20), ('20x20@2x', 40), ('20x20@3x', 60), ('29x29@1x', 29), ('29x29@2x', 58),
        ('29x29@3x', 87), ('40x40@1x', 40), ('40x40@2x', 80), ('40x40@3x', 120), ('60x60@2x', 120),
        ('60x60@3x', 180), ('76x76@1x', 76), ('76x76@2x', 152), ('83.5x83.5@2x', 167), ('1024x1024@1x', 1024),
      ]) {
        write('$ios/Icon-App-$name.png', square, px, opaque: true);
      }
      // Web / PWA.
      write('web/icons/Icon-192.png', rounded, 192);
      write('web/icons/Icon-512.png', rounded, 512);
      write('web/icons/Icon-maskable-192.png', maskable, 192);
      write('web/icons/Icon-maskable-512.png', maskable, 512);
      write('web/favicon.png', rounded, 32);
      // Store listing (Play Store needs 512 px).
      Directory('docs/store').createSync(recursive: true);
      write('docs/store/icon-512.png', square, 512, opaque: true);
    });
  });
}
