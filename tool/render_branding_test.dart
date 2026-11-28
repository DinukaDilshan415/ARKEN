// Renders the ARKEN icon and splash artwork from the in-app logo painter,
// so the icons always match the logo in the UI.
//
//   flutter test tool/render_branding_test.dart
//   dart run flutter_launcher_icons
//   dart run flutter_native_splash:create
//
// Outputs go to assets/branding/.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:arken/core/theme/arken_colors.dart';
import 'package:arken/core/widgets/arken_logo.dart';

/// Draws the logo centred, [logoFraction] of the canvas tall, optionally on
/// a solid background.
Future<void> _render(
  String name, {
  required int size,
  required double logoFraction,
  Color? background,
  double cornerRadius = 0,
}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  final full = Rect.fromLTWH(0, 0, size.toDouble(), size.toDouble());
  if (background != null) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(full, Radius.circular(cornerRadius)),
      Paint()..color = background,
    );
  }
  final h = size * logoFraction;
  final w = h * 1.04;
  canvas
    ..save()
    // Optical centring: the mark is a triangle, so nudge it down slightly.
    ..translate((size - w) / 2, (size - h) / 2 + h * 0.03);
  const ArkenLogoPainter().paint(canvas, Size(w, h));
  canvas.restore();

  final image = await recorder.endRecording().toImage(size, size);
  final png = await image.toByteData(format: ui.ImageByteFormat.png);
  File('assets/branding/$name.png')
    ..createSync(recursive: true)
    ..writeAsBytesSync(png!.buffer.asUint8List());
}

void main() {
  testWidgets('render branding assets', (tester) async {
    await tester.runAsync(() async {
      // Full-bleed square icon (iOS, Windows, macOS, legacy Android). The OS
      // applies its own mask; no transparency allowed on iOS.
      await _render(
        'app_icon',
        size: 1024,
        logoFraction: 0.50,
        background: ArkenColors.background,
      );
      // Android adaptive icon foreground: transparent, logo inside the
      // 66% safe zone so any launcher mask keeps it whole.
      await _render('app_icon_foreground', size: 1024, logoFraction: 0.36);
      // Native splash image (Android ≤11, iOS): logo on transparent.
      await _render('splash_logo', size: 768, logoFraction: 0.42);
      // Android 12+ splash icon: must fit the 2/3 inner circle of 1152 px.
      await _render('splash_logo_android12', size: 1152, logoFraction: 0.34);
    });
    for (final f in [
      'app_icon',
      'app_icon_foreground',
      'splash_logo',
      'splash_logo_android12',
    ]) {
      expect(File('assets/branding/$f.png').existsSync(), isTrue);
    }
  });
}
