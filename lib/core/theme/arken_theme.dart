import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import 'arken_colors.dart';
import 'arken_status_colors.dart';

/// Whether to use Space Grotesk / Inter. Off in tests (fonts can't load).
final googleFontsProvider = Provider<bool>((ref) => true);

final lightThemeProvider = Provider<ThemeData>(
  (ref) => ArkenTheme.light(useGoogleFonts: ref.watch(googleFontsProvider)),
);

final darkThemeProvider = Provider<ThemeData>(
  (ref) => ArkenTheme.dark(useGoogleFonts: ref.watch(googleFontsProvider)),
);

/// The ARKEN light and dark themes. Screens read colours only from
/// `colorScheme` (and `ArkenStatusColors` for success/warning), never from
/// the palettes directly, so both themes stay consistent.
///
/// Role mapping:
/// * `surface` – page background
/// * `surfaceContainerLowest` – detail pane / viewer background
/// * `surfaceContainer` – cards, inputs, tiles
/// * `outlineVariant` – borders, inactive segments
/// * `onSurface` / `onSurfaceVariant` – text / muted text
/// * `secondary` – links and accent icons
/// * `primaryContainer` – selected list item
/// * `inverseSurface` – confirmation toasts
abstract final class ArkenTheme {
  /// Corner radius for buttons, inputs and cards.
  static const radius = 16.0;

  /// Height of primary buttons and text fields.
  static const controlHeight = 56.0;

  /// Monospace style for recovery keys and other codes.
  static const mono = TextStyle(
    fontFamily: 'monospace',
    fontFamilyFallback: ['Consolas', 'Menlo', 'Roboto Mono', 'Courier New'],
    fontWeight: FontWeight.w600,
    letterSpacing: 1,
  );

  static const darkScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: ArkenColors.primary,
    onPrimary: ArkenColors.text,
    primaryContainer: Color(0xFF14213D),
    onPrimaryContainer: Color(0xFFDBEAFE),
    secondary: ArkenColors.accentText,
    onSecondary: ArkenColors.background,
    surface: ArkenColors.background,
    onSurface: ArkenColors.text,
    onSurfaceVariant: ArkenColors.mutedText,
    surfaceContainerLowest: Color(0xFF0D1218),
    surfaceContainerLow: Color(0xFF0F151E),
    surfaceContainer: ArkenColors.surface,
    surfaceContainerHigh: Color(0xFF172033),
    surfaceContainerHighest: ArkenColors.border,
    outline: Color(0xFF374151),
    outlineVariant: ArkenColors.border,
    error: ArkenColors.error,
    onError: ArkenColors.text,
    errorContainer: Color(0xFF2A1215),
    onErrorContainer: Color(0xFFFCA5A5),
    inverseSurface: ArkenColors.text,
    onInverseSurface: ArkenColors.background,
    inversePrimary: Color(0xFF1D4ED8),
    shadow: Color(0xFF000000),
    scrim: Color(0xFF000000),
  );

  static const lightScheme = ColorScheme(
    brightness: Brightness.light,
    primary: ArkenColors.primary,
    onPrimary: Color(0xFFFFFFFF),
    primaryContainer: Color(0xFFDBEAFE),
    onPrimaryContainer: Color(0xFF1E3A8A),
    secondary: ArkenLightColors.link,
    onSecondary: Color(0xFFFFFFFF),
    surface: ArkenLightColors.background,
    onSurface: ArkenLightColors.text,
    onSurfaceVariant: ArkenLightColors.mutedText,
    surfaceContainerLowest: Color(0xFFF1F5F9),
    surfaceContainerLow: Color(0xFFF8FAFC),
    surfaceContainer: ArkenLightColors.surface,
    surfaceContainerHigh: Color(0xFFF1F5F9),
    surfaceContainerHighest: ArkenLightColors.border,
    outline: Color(0xFFCBD5E1),
    outlineVariant: ArkenLightColors.border,
    error: Color(0xFFDC2626),
    onError: Color(0xFFFFFFFF),
    errorContainer: Color(0xFFFEF2F2),
    onErrorContainer: Color(0xFF991B1B),
    inverseSurface: ArkenLightColors.text,
    onInverseSurface: ArkenLightColors.background,
    inversePrimary: ArkenColors.accentText,
    shadow: Color(0xFF0F172A),
    scrim: Color(0xFF000000),
  );

  /// Dark theme (the default): Space Grotesk headings, Inter body text.
  /// Set [useGoogleFonts] to false to use the platform font (tests).
  static ThemeData dark({bool useGoogleFonts = true}) =>
      _build(darkScheme, ArkenStatusColors.dark, useGoogleFonts);

  static ThemeData light({bool useGoogleFonts = true}) =>
      _build(lightScheme, ArkenStatusColors.light, useGoogleFonts);

  static ThemeData _build(
    ColorScheme scheme,
    ArkenStatusColors status,
    bool useGoogleFonts,
  ) {
    final base = ThemeData(
      useMaterial3: true,
      brightness: scheme.brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: scheme.surface,
      extensions: [status],
    );

    final textTheme = _textTheme(
      base.textTheme,
      useGoogleFonts,
    ).apply(bodyColor: scheme.onSurface, displayColor: scheme.onSurface);

    final rounded = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
    );
    final buttonText = textTheme.titleMedium?.copyWith(
      fontWeight: FontWeight.w600,
    );

    OutlineInputBorder inputBorder(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(radius),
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
        shape: rounded,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: scheme.primary,
          foregroundColor: scheme.onPrimary,
          disabledBackgroundColor: scheme.primary.withValues(alpha: 0.35),
          disabledForegroundColor: scheme.onPrimary.withValues(alpha: 0.6),
          minimumSize: const Size.fromHeight(controlHeight),
          textStyle: buttonText,
          shape: rounded,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: scheme.surfaceContainer,
          foregroundColor: scheme.onSurface,
          minimumSize: const Size.fromHeight(controlHeight),
          side: BorderSide(color: scheme.outlineVariant),
          textStyle: buttonText,
          shape: rounded,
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
        shape: const StadiumBorder(),
        labelStyle: textTheme.titleSmall?.copyWith(color: scheme.onSurface),
        secondaryLabelStyle: textTheme.titleSmall?.copyWith(
          color: scheme.onPrimary,
          fontWeight: FontWeight.w700,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: scheme.surfaceContainerHigh,
        contentTextStyle: TextStyle(color: scheme.onSurface),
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
      dialogTheme: DialogThemeData(backgroundColor: scheme.surfaceContainer),
    );
  }

  static TextTheme _textTheme(TextTheme base, bool useGoogleFonts) {
    if (!useGoogleFonts) return base;
    final body = GoogleFonts.interTextTheme(base);
    TextStyle? heading(TextStyle? s) => GoogleFonts.spaceGrotesk(textStyle: s);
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
