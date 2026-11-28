import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:arken/core/theme/arken_colors.dart';
import 'package:arken/core/theme/arken_status_colors.dart';
import 'package:arken/core/theme/arken_theme.dart';

/// WCAG 2 contrast ratio.
double contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  final dark = ArkenTheme.dark(useGoogleFonts: false);
  final light = ArkenTheme.light(useGoogleFonts: false);

  group('dark theme (default)', () {
    test('uses the ARKEN dark palette', () {
      final s = dark.colorScheme;
      expect(dark.brightness, Brightness.dark);
      expect(dark.scaffoldBackgroundColor, ArkenColors.background);
      expect(s.surface, ArkenColors.background);
      expect(s.surfaceContainer, ArkenColors.surface);
      expect(s.outlineVariant, ArkenColors.border);
      expect(s.onSurface, ArkenColors.text);
      expect(s.onSurfaceVariant, ArkenColors.mutedText);
      expect(s.secondary, ArkenColors.accentText);
      expect(s.primary, ArkenColors.primary);
      expect(dark.textTheme.bodyMedium?.color, ArkenColors.text);
      expect(dark.extension<ArkenStatusColors>(), ArkenStatusColors.dark);
    });
  });

  group('light theme', () {
    test('uses the requested light palette', () {
      final s = light.colorScheme;
      expect(light.brightness, Brightness.light);
      expect(light.scaffoldBackgroundColor, const Color(0xFFF8FAFC));
      expect(s.surface, const Color(0xFFF8FAFC)); // bg
      expect(s.surfaceContainer, const Color(0xFFFFFFFF)); // surface
      expect(s.outlineVariant, const Color(0xFFE2E8F0)); // border
      expect(s.onSurface, const Color(0xFF111827)); // text
      expect(s.onSurfaceVariant, const Color(0xFF475569)); // muted
      expect(s.secondary, const Color(0xFF1D4ED8)); // link
      expect(light.textTheme.bodyMedium?.color, const Color(0xFF111827));
      expect(light.extension<ArkenStatusColors>(), ArkenStatusColors.light);
    });

    test('components follow the scheme', () {
      final s = light.colorScheme;
      expect(light.inputDecorationTheme.fillColor, s.surfaceContainer);
      expect(light.cardTheme.color, s.surfaceContainer);
      expect(
        light.textButtonTheme.style?.foregroundColor?.resolve({}),
        s.secondary,
      );
      expect(light.dividerTheme.color, s.outlineVariant);
    });
  });

  group('readability (WCAG AA, 4.5:1 for text)', () {
    for (final (name, theme) in [('dark', dark), ('light', light)]) {
      final s = theme.colorScheme;
      final status = theme.extension<ArkenStatusColors>()!;
      test('$name: text, muted text and links on page and cards', () {
        for (final bg in [s.surface, s.surfaceContainer]) {
          expect(contrast(s.onSurface, bg), greaterThan(4.5));
          expect(contrast(s.onSurfaceVariant, bg), greaterThan(4.5));
          expect(contrast(s.secondary, bg), greaterThan(4.5));
        }
        expect(contrast(s.onPrimary, s.primary), greaterThan(4.5));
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
      });
    }
  });

  test('status colours interpolate for theme animations', () {
    final mid = ArkenStatusColors.dark.lerp(ArkenStatusColors.light, 0.5);
    expect(mid.success, isNot(ArkenStatusColors.dark.success));
    expect(ArkenStatusColors.dark.lerp(null, 0.5), ArkenStatusColors.dark);
    expect(
      ArkenStatusColors.dark.copyWith(warning: const Color(0xFF000000)).warning,
      const Color(0xFF000000),
    );
  });

  group('no hard-coded colours in screens', () {
    // Only the theme, the brand mark and the avatar palette may hold
    // literal colours; everything else reads colorScheme / context.status.
    const allowed = {
      'lib/core/widgets/arken_logo.dart',
      'lib/features/items/presentation/widgets/item_avatar.dart',
    };
    final pattern = RegExp(
      r'ArkenColors\.|ArkenLightColors\.|Color\(0x|Colors\.(?!transparent)',
    );

    test('every file outside lib/core/theme uses theme roles', () {
      final offenders = <String>[];
      for (final f in Directory('lib').listSync(recursive: true)) {
        final path = f.path.replaceAll(r'\', '/');
        if (f is! File ||
            !path.endsWith('.dart') ||
            path.startsWith('lib/core/theme/') ||
            allowed.contains(path)) {
          continue;
        }
        final lines = f.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          if (pattern.hasMatch(lines[i])) offenders.add('$path:${i + 1}');
        }
      }
      expect(offenders, isEmpty, reason: offenders.join('\n'));
    });
  });
}
