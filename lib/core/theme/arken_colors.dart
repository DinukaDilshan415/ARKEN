import 'package:material_ui/material_ui.dart';

/// ARKEN dark palette (the default theme, the native splash and the brand
/// mark). Screens never use these directly: read
/// `Theme.of(context).colorScheme` or `context.status` instead, so both
/// themes work. Only `lib/core/theme`, the logo and the icon artwork may.
abstract final class ArkenColors {
  /// Deep Black – app background.
  static const Color background = Color(0xFF0B0F14);

  /// Midnight Blue – cards and surfaces.
  static const Color surface = Color(0xFF111827);

  /// Electric Blue – primary actions.
  static const Color primary = Color(0xFF2563EB);

  /// Light blue – accent text and links.
  static const Color accentText = Color(0xFF60A5FA);

  /// Cloud White – main text.
  static const Color text = Color(0xFFF8FAFC);

  /// Muted text – secondary labels and hints.
  static const Color mutedText = Color(0xFF94A3B8);

  /// Subtle borders and inactive progress segments.
  static const Color border = Color(0xFF1F2937);

  /// Error / destructive actions.
  static const Color error = Color(0xFFEF4444);

  /// Success, met requirements, strong passwords.
  static const Color success = Color(0xFF34D399);

  /// Fair password strength.
  static const Color caution = Color(0xFFF59E0B);

  /// Warning text and icons.
  static const Color warning = Color(0xFFFCD34D);

  /// Warning banner background and border.
  static const Color warningSurface = Color(0xFF1C1912);
  static const Color warningBorder = Color(0xFF3F3517);
}

/// ARKEN light palette.
abstract final class ArkenLightColors {
  static const Color background = Color(0xFFF8FAFC);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color border = Color(0xFFE2E8F0);
  static const Color text = Color(0xFF111827);
  static const Color mutedText = Color(0xFF475569);
  static const Color link = Color(0xFF1D4ED8);
}
