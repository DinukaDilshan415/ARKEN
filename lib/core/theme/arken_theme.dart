import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import 'arken_brand_colors.dart';
import 'arken_palettes.dart';
import 'arken_shapes.dart';
import 'arken_status_colors.dart';
import 'palette_controller.dart';

/// Whether to use the Google fonts. Off in tests (fonts can't load).
final googleFontsProvider = Provider<bool>((ref) => true);

final lightThemeProvider = Provider<ThemeData>(
  (ref) => ArkenTheme.build(
    ref.watch(paletteProvider),
    Brightness.light,
    useGoogleFonts: ref.watch(googleFontsProvider),
  ),
);

final darkThemeProvider = Provider<ThemeData>(
  (ref) => ArkenTheme.build(
    ref.watch(paletteProvider),
    Brightness.dark,
    useGoogleFonts: ref.watch(googleFontsProvider),
  ),
);

/// Heading and body font families of a palette.
typedef ArkenFonts = ({String heading, String body});

/// Builds every ARKEN theme from an [ArkenPalette] and a [Brightness].
/// Screens read colours only from `colorScheme`, `context.status` and
/// `context.brand`, and radii from `context.shapes`, never from the
/// palettes, so every palette/brightness combination stays consistent.
///
/// Role mapping (palette → `ColorScheme`):
/// * background → `surface` (page)
/// * surface → `surfaceContainer` (cards, inputs, tiles)
/// * border → `outlineVariant`
/// * text / muted → `onSurface` / `onSurfaceVariant`
/// * primary → `primary` (main actions)
/// * link → `secondary` (links, accent icons)
/// * accent → `tertiary` (add button, FAB, highlights)
///
/// Derived: `surfaceContainerLowest` (detail pane), `primaryContainer`
/// (selected list item), `inverseSurface` (toasts).
abstract final class ArkenTheme {
  /// Height of primary buttons and text fields.
  static const controlHeight = 56.0;

  /// Monospace style for recovery keys and other codes.
  static const mono = TextStyle(
    fontFamily: 'monospace',
    fontFamilyFallback: ['Consolas', 'Menlo', 'Roboto Mono', 'Courier New'],
    fontWeight: FontWeight.w600,
    letterSpacing: 1,
  );

  static const _white = Color(0xFFFFFFFF);
  static const _black = Color(0xFF000000);

  static ArkenFonts fontsFor(ArkenPalette palette) => switch (palette) {
    ArkenPalette.midnightBlue => (heading: 'Space Grotesk', body: 'Inter'),
    ArkenPalette.emeraldVault => (
      heading: 'Plus Jakarta Sans',
      body: 'Plus Jakarta Sans',
    ),
  };

  static ArkenShapes shapesFor(ArkenPalette palette) => switch (palette) {
    ArkenPalette.midnightBlue => ArkenShapes.midnight,
    ArkenPalette.emeraldVault => ArkenShapes.emerald,
  };

  /// WCAG contrast ratio between two opaque colours.
  static double contrast(Color a, Color b) {
    final la = a.computeLuminance();
    final lb = b.computeLuminance();
    return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
  }

  /// Whichever of [light] / [dark] reads better on [background].
  static Color _on(Color background, Color light, Color dark) =>
      contrast(light, background) >= contrast(dark, background) ? light : dark;

  static ColorScheme schemeFor(ArkenPalette palette, Brightness brightness) {
    final p = ArkenPalettes.of(palette, brightness);
    final isDark = brightness == Brightness.dark;
    // The palette's darkest ink (its light-mode text colour).
    final ink = ArkenPalettes.of(palette, Brightness.light).text;
    Color mix(Color a, Color b, double t) => Color.lerp(a, b, t)!;
    Color tint(Color c, double alpha) =>
        Color.alphaBlend(c.withValues(alpha: alpha), p.surface);

    return ColorScheme(
      brightness: brightness,
      primary: p.primary,
      onPrimary: _white,
      primaryContainer: tint(p.primary, isDark ? 0.3 : 0.12),
      onPrimaryContainer: isDark ? p.text : mix(p.primary, ink, 0.45),
      secondary: p.link,
      onSecondary: _on(p.link, _white, ink),
      tertiary: p.accent,
      onTertiary: _on(p.accent, _white, ink),
      tertiaryContainer: tint(p.accent, isDark ? 0.22 : 0.16),
      onTertiaryContainer: isDark ? p.accent : mix(p.accent, ink, 0.6),
      surface: p.background,
      onSurface: p.text,
      onSurfaceVariant: p.muted,
      surfaceContainerLowest: isDark
          ? mix(p.background, p.surface, 0.3)
          : mix(p.background, p.border, 0.4),
      surfaceContainerLow: mix(p.background, p.surface, 0.5),
      surfaceContainer: p.surface,
      surfaceContainerHigh: mix(p.surface, p.border, 0.5),
      surfaceContainerHighest: p.border,
      outline: mix(p.border, p.muted, 0.35),
      outlineVariant: p.border,
      error: isDark ? const Color(0xFFEF4444) : const Color(0xFFDC2626),
      onError: _white,
      errorContainer: isDark
          ? const Color(0xFF2A1215)
          : const Color(0xFFFEF2F2),
      onErrorContainer: isDark
          ? const Color(0xFFFCA5A5)
          : const Color(0xFF991B1B),
      inverseSurface: p.text,
      onInverseSurface: p.background,
      inversePrimary: p.link,
      shadow: _black,
      scrim: _black,
    );
  }

  static ArkenBrandColors brandFor(
    ArkenPalette palette,
    Brightness brightness,
  ) {
    final p = ArkenPalettes.of(palette, brightness);
    final d = ArkenPalettes.of(palette, Brightness.dark);
    final isDark = brightness == Brightness.dark;
    final emerald = palette == ArkenPalette.emeraldVault;
    // Hero panels stay dark: ink in light mode, the card colour in dark.
    final hero = isDark ? p.surface : p.text;
    final tile = Color.lerp(hero, d.border, 0.8)!;
    return ArkenBrandColors(
      hero: hero,
      onHero: d.text,
      heroMuted: d.muted,
      heroTile: tile,
      heroAccent: d.link,
      heroHighlight: d.accent,
      heroSelected: isDark ? tile : p.background,
      onHeroSelected: isDark ? d.text : p.text,
      logo: emerald && isDark ? d.link : p.primary,
      logoOnHero: emerald ? d.link : d.primary,
      logoKeyhole: emerald ? p.accent : d.link,
    );
  }

  /// The theme for [palette] in [brightness]. Set [useGoogleFonts] to
  /// false to use the platform font (tests, boot screen).
  static ThemeData build(
    ArkenPalette palette,
    Brightness brightness, {
    bool useGoogleFonts = true,
  }) {
    final scheme = schemeFor(palette, brightness);
    final shapes = shapesFor(palette);
    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: scheme.surface,
      extensions: [
        ArkenStatusColors.of(palette, brightness),
        brandFor(palette, brightness),
        shapes,
      ],
    );

    final textTheme = _textTheme(
      base.textTheme,
      palette,
      useGoogleFonts,
    ).apply(bodyColor: scheme.onSurface, displayColor: scheme.onSurface);

    // Buttons: stadium with pill shapes. Inputs: at most half their height,
    // so multi-line fields don't turn into capsules.
    final OutlinedBorder control = shapes.pill
        ? const StadiumBorder()
        : RoundedRectangleBorder(borderRadius: shapes.control);
    final inputRadius = BorderRadius.circular(
      math.min(shapes.controlRadius, controlHeight / 2),
    );
    final card = RoundedRectangleBorder(borderRadius: shapes.card);
    final buttonText = textTheme.titleMedium?.copyWith(
      fontWeight: FontWeight.w600,
    );

    OutlineInputBorder inputBorder(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: inputRadius,
          borderSide: BorderSide(color: color, width: width),
        );

    return base.copyWith(
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge,
      ),
      cardTheme: CardThemeData(
        color: scheme.surfaceContainer,
        elevation: 0,
        shape: card,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: scheme.primary,
          foregroundColor: scheme.onPrimary,
          disabledBackgroundColor: scheme.primary.withValues(alpha: 0.35),
          disabledForegroundColor: scheme.onPrimary.withValues(alpha: 0.6),
          minimumSize: const Size.fromHeight(controlHeight),
          textStyle: buttonText,
          shape: control,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: scheme.surfaceContainer,
          foregroundColor: scheme.onSurface,
          minimumSize: const Size.fromHeight(controlHeight),
          side: BorderSide(color: scheme.outlineVariant),
          textStyle: buttonText,
          shape: control,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: scheme.secondary,
          textStyle: textTheme.bodyLarge,
          padding: EdgeInsets.zero,
          minimumSize: const Size(48, 40),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected)
                ? scheme.primary
                : scheme.surfaceContainer,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected)
                ? scheme.onPrimary
                : scheme.onSurface,
          ),
          side: WidgetStatePropertyAll(
            BorderSide(color: scheme.outlineVariant),
          ),
          textStyle: WidgetStatePropertyAll(textTheme.titleSmall),
          shape: WidgetStatePropertyAll(control),
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? scheme.primary
              : Colors.transparent,
        ),
        checkColor: WidgetStatePropertyAll(scheme.onPrimary),
        side: BorderSide(color: scheme.onSurfaceVariant, width: 1.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainer,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 18,
        ),
        hintStyle: TextStyle(color: scheme.onSurfaceVariant),
        prefixIconColor: scheme.onSurfaceVariant,
        suffixIconColor: scheme.onSurfaceVariant,
        border: inputBorder(scheme.outlineVariant),
        enabledBorder: inputBorder(scheme.outlineVariant),
        focusedBorder: inputBorder(scheme.primary, 1.5),
        errorBorder: inputBorder(scheme.error),
        focusedErrorBorder: inputBorder(scheme.error, 1.5),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: scheme.surface,
        selectedColor: scheme.primary,
        side: BorderSide(color: scheme.outlineVariant),
        shape: shapes.pill
            ? const StadiumBorder()
            : RoundedRectangleBorder(borderRadius: shapes.small),
        labelStyle: textTheme.titleSmall?.copyWith(color: scheme.onSurface),
        secondaryLabelStyle: textTheme.titleSmall?.copyWith(
          color: scheme.onPrimary,
          fontWeight: FontWeight.w700,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: scheme.tertiary,
        foregroundColor: scheme.onTertiary,
        shape: shapes.pill ? const CircleBorder() : card,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: scheme.surfaceContainerHigh,
        contentTextStyle: TextStyle(color: scheme.onSurface),
        shape: card,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surfaceContainer,
        indicatorColor: scheme.primary,
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: scheme.surfaceContainer,
        indicatorColor: scheme.primary,
        selectedIconTheme: IconThemeData(color: scheme.onPrimary),
        unselectedIconTheme: IconThemeData(color: scheme.onSurfaceVariant),
      ),
      dividerTheme: DividerThemeData(color: scheme.outlineVariant),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surfaceContainer,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surfaceContainer,
        shape: card,
      ),
    );
  }

  static TextTheme _textTheme(
    TextTheme base,
    ArkenPalette palette,
    bool useGoogleFonts,
  ) {
    if (!useGoogleFonts) return base;
    switch (palette) {
      case ArkenPalette.emeraldVault:
        return GoogleFonts.plusJakartaSansTextTheme(base);
      case ArkenPalette.midnightBlue:
        final body = GoogleFonts.interTextTheme(base);
        TextStyle? heading(TextStyle? s) =>
            GoogleFonts.spaceGrotesk(textStyle: s);
        return body.copyWith(
          displayLarge: heading(body.displayLarge),
          displayMedium: heading(body.displayMedium),
          displaySmall: heading(body.displaySmall),
          headlineLarge: heading(body.headlineLarge),
          headlineMedium: heading(body.headlineMedium),
          headlineSmall: heading(body.headlineSmall),
          titleLarge: heading(body.titleLarge),
        );
    }
  }
}
