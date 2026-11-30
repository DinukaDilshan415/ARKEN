import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:arken/core/theme/arken_brand_colors.dart';
import 'package:arken/core/theme/arken_palettes.dart';
import 'package:arken/core/theme/arken_shapes.dart';
import 'package:arken/core/theme/arken_status_colors.dart';
import 'package:arken/core/theme/arken_theme.dart';

double contrast(Color a, Color b) => ArkenTheme.contrast(a, b);

void main() {
  final combos = [
    for (final palette in ArkenPalette.values)
      for (final brightness in Brightness.values) (palette, brightness),
  ];

  ThemeData themeOf(ArkenPalette p, Brightness b) =>
      ArkenTheme.build(p, b, useGoogleFonts: false);

  group('palette → ColorScheme', () {
    for (final (palette, brightness) in combos) {
      final name = '${palette.name}/${brightness.name}';

      test('$name uses the palette values', () {
        final theme = themeOf(palette, brightness);
        final p = ArkenPalettes.of(palette, brightness);
        final s = theme.colorScheme;
        expect(theme.brightness, brightness);
        expect(theme.scaffoldBackgroundColor, p.background);
        expect(s.surface, p.background);
        expect(s.surfaceContainer, p.surface);
        expect(s.outlineVariant, p.border);
        expect(s.onSurface, p.text);
        expect(s.onSurfaceVariant, p.muted);
        expect(s.primary, p.primary);
        expect(s.secondary, p.link);
        expect(s.tertiary, p.accent);
        expect(theme.textTheme.bodyMedium?.color, p.text);
      });

      test('$name carries status, brand and shape extensions', () {
        final theme = themeOf(palette, brightness);
        expect(
          theme.extension<ArkenStatusColors>(),
          ArkenStatusColors.of(palette, brightness),
        );
        expect(
          theme.extension<ArkenBrandColors>(),
          ArkenTheme.brandFor(palette, brightness),
        );
        expect(theme.extension<ArkenShapes>(), ArkenTheme.shapesFor(palette));
      });
    }

    test('the user-supplied palette values', () {
      final emeraldLight = ArkenPalettes.of(
        ArkenPalette.emeraldVault,
        Brightness.light,
      );
      expect(emeraldLight.background, const Color(0xFFF6F4EE));
      expect(emeraldLight.primary, const Color(0xFF0F766E));
      expect(emeraldLight.accent, const Color(0xFFD4A24C));
      final midnightDark = ArkenPalettes.of(
        ArkenPalette.midnightBlue,
        Brightness.dark,
      );
      expect(midnightDark.background, const Color(0xFF0B0F14));
      expect(midnightDark.surface, const Color(0xFF111827));
      expect(midnightDark.primary, const Color(0xFF2563EB));
    });
  });

  group('fonts and shapes', () {
    test('Midnight Blue: Space Grotesk / Inter, 14 px corners', () {
      expect(ArkenTheme.fontsFor(ArkenPalette.midnightBlue), (
        heading: 'Space Grotesk',
        body: 'Inter',
      ));
      final theme = themeOf(ArkenPalette.midnightBlue, Brightness.dark);
      final shapes = theme.extension<ArkenShapes>()!;
      expect(shapes.pill, isFalse);
      expect(shapes.cardRadius, 14);
      expect(shapes.controlRadius, 14);
      expect(
        theme.filledButtonTheme.style?.shape?.resolve({}),
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      );
      expect(
        (theme.inputDecorationTheme.enabledBorder! as OutlineInputBorder)
            .borderRadius,
        BorderRadius.circular(14),
      );
      expect(
        theme.cardTheme.shape,
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      );
    });

    test('Emerald Vault: Plus Jakarta Sans, pills and 24 px cards', () {
      expect(ArkenTheme.fontsFor(ArkenPalette.emeraldVault), (
        heading: 'Plus Jakarta Sans',
        body: 'Plus Jakarta Sans',
      ));
      final theme = themeOf(ArkenPalette.emeraldVault, Brightness.light);
      final shapes = theme.extension<ArkenShapes>()!;
      expect(shapes.pill, isTrue);
      expect(shapes.cardRadius, 24);
      expect(
        theme.filledButtonTheme.style?.shape?.resolve({}),
        const StadiumBorder(),
      );
      expect(
        theme.segmentedButtonTheme.style?.shape?.resolve({}),
        const StadiumBorder(),
      );
      // Inputs: half the control height, so multi-line fields stay sane.
      expect(
        (theme.inputDecorationTheme.enabledBorder! as OutlineInputBorder)
            .borderRadius,
        BorderRadius.circular(ArkenTheme.controlHeight / 2),
      );
      expect(
        theme.cardTheme.shape,
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      );
      expect(theme.floatingActionButtonTheme.shape, const CircleBorder());
      expect(
        theme.floatingActionButtonTheme.backgroundColor,
        theme.colorScheme.tertiary,
      );
    });

    test('icon buttons are round with pills, soft squares otherwise', () {
      expect(ArkenShapes.emerald.iconButton(48), BorderRadius.circular(24));
      expect(
        ArkenShapes.midnight.iconButton(48),
        BorderRadius.circular(48 * 0.28),
      );
    });
  });

  group('readability (WCAG AA: 4.5:1 text, 3:1 icons)', () {
    for (final (palette, brightness) in combos) {
      final name = '${palette.name}/${brightness.name}';
      final theme = themeOf(palette, brightness);
      final s = theme.colorScheme;
      final status = theme.extension<ArkenStatusColors>()!;
      final brand = theme.extension<ArkenBrandColors>()!;

      test('$name: text, muted text and links on page and cards', () {
        for (final bg in [s.surface, s.surfaceContainer]) {
          expect(contrast(s.onSurface, bg), greaterThan(4.5));
          expect(contrast(s.onSurfaceVariant, bg), greaterThan(4.5));
          expect(contrast(s.secondary, bg), greaterThan(4.5));
        }
        expect(contrast(s.onSurface, s.primaryContainer), greaterThan(4.5));
        expect(contrast(s.onPrimary, s.primary), greaterThan(4.5));
        expect(contrast(s.onTertiary, s.tertiary), greaterThan(4.5));
        expect(
          contrast(s.onInverseSurface, s.inverseSurface),
          greaterThan(4.5),
        );
      });

      test('$name: status colours on their backgrounds', () {
        expect(contrast(status.success, s.surfaceContainer), greaterThan(4.5));
        expect(
          contrast(status.success, status.successContainer),
          greaterThan(4.5),
        );
        expect(
          contrast(status.warning, status.warningContainer),
          greaterThan(4.5),
        );
        expect(contrast(s.error, s.surfaceContainer), greaterThan(3.0));
        expect(contrast(status.caution, s.surfaceContainer), greaterThan(3.0));
        expect(
          contrast(status.successOnInverse, s.inverseSurface),
          greaterThan(3.0),
        );
      });

      test('$name: hero panels', () {
        for (final fg in [
          brand.onHero,
          brand.heroMuted,
          brand.heroAccent,
          brand.heroHighlight,
        ]) {
          expect(contrast(fg, brand.hero), greaterThan(4.5));
        }
        expect(contrast(brand.onHero, brand.heroTile), greaterThan(4.5));
        expect(
          contrast(brand.onHeroSelected, brand.heroSelected),
          greaterThan(4.5),
        );
        expect(contrast(s.secondary, brand.heroSelected), greaterThan(3.0));
        expect(contrast(brand.logoOnHero, brand.hero), greaterThan(3.0));
        expect(contrast(brand.logo, s.surface), greaterThan(3.0));
      });
    }
  });

  test('extensions interpolate for theme animations', () {
    const a = ArkenStatusColors.midnightDark;
    final mid = a.lerp(ArkenStatusColors.emeraldLight, 0.5);
    expect(mid.success, isNot(a.success));
    expect(a.lerp(null, 0.5), a);
    expect(
      a.copyWith(warning: const Color(0xFF000000)).warning,
      const Color(0xFF000000),
    );

    final shapes = ArkenShapes.midnight.lerp(ArkenShapes.emerald, 0.5);
    expect(shapes.cardRadius, 19);
    expect(ArkenShapes.midnight.copyWith(cardRadius: 3).cardRadius, 3);

    final dark = ArkenTheme.brandFor(
      ArkenPalette.emeraldVault,
      Brightness.dark,
    );
    final light = ArkenTheme.brandFor(
      ArkenPalette.emeraldVault,
      Brightness.light,
    );
    expect(dark.lerp(light, 1), light);
    expect(dark.lerp(null, 0.5), dark);
    expect(
      dark.copyWith(hero: const Color(0xFF000000)).hero,
      const Color(0xFF000000),
    );
  });

  group('no hard-coded colours or card radii in screens', () {
    // Only the theme and the brand mark may hold
    // literal colours; everything else reads colorScheme / context.status /
    // context.brand, and card-sized radii come from context.shapes.
    const allowed = {'lib/core/widgets/arken_logo.dart'};
    final colour = RegExp(
      r'ArkenColors\.|ArkenPalettes\.|Color\(0x|Colors\.(?!transparent)',
    );
    final radius = RegExp(r'Radius\.circular\((1[2-9]|[2-9]\d)\)');

    test('every file outside lib/core/theme uses theme roles', () {
      final offenders = <String>[];
      for (final f in Directory('lib').listSync(recursive: true)) {
        final path = f.path.replaceAll(r'\', '/');
        if (f is! File ||
            !path.endsWith('.dart') ||
            path.startsWith('lib/core/theme/')) {
          continue;
        }
        final lines = f.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          final line = lines[i];
          if ((!allowed.contains(path) && colour.hasMatch(line)) ||
              radius.hasMatch(line)) {
            offenders.add('$path:${i + 1}: ${line.trim()}');
          }
        }
      }
      expect(offenders, isEmpty, reason: offenders.join('\n'));
    });
  });
}
