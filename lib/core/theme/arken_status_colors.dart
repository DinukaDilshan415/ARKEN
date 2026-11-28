import 'package:material_ui/material_ui.dart';

/// Status colours that [ColorScheme] has no roles for (success, caution,
/// warning). Everything else comes from the scheme.
@immutable
class ArkenStatusColors extends ThemeExtension<ArkenStatusColors> {
  const ArkenStatusColors({
    required this.success,
    required this.successContainer,
    required this.successBorder,
    required this.successOnInverse,
    required this.caution,
    required this.warning,
    required this.warningContainer,
    required this.warningBorder,
  });

  /// Strong passwords, met requirements, "verified".
  final Color success;
  final Color successContainer;
  final Color successBorder;

  /// Success icon on `colorScheme.inverseSurface` (toasts).
  final Color successOnInverse;

  /// Fair password strength.
  final Color caution;

  /// Warning text and icons; [warningContainer]/[warningBorder] for banners.
  final Color warning;
  final Color warningContainer;
  final Color warningBorder;

  static const dark = ArkenStatusColors(
    success: Color(0xFF34D399),
    successContainer: Color(0xFF0F2119),
    successBorder: Color(0xFF1E5B3E),
    successOnInverse: Color(0xFF16A34A),
    caution: Color(0xFFF59E0B),
    warning: Color(0xFFFCD34D),
    warningContainer: Color(0xFF1C1912),
    warningBorder: Color(0xFF3F3517),
  );

  /// Darker shades than [dark]: the same hues on white must stay readable
  /// (≥ 4.5:1 for text).
  static const light = ArkenStatusColors(
    success: Color(0xFF047857),
    successContainer: Color(0xFFECFDF5),
    successBorder: Color(0xFFA7F3D0),
    successOnInverse: Color(0xFF34D399),
    caution: Color(0xFFB45309),
    warning: Color(0xFF92400E),
    warningContainer: Color(0xFFFFFBEB),
    warningBorder: Color(0xFFFDE68A),
  );

  @override
  ArkenStatusColors copyWith({
    Color? success,
    Color? successContainer,
    Color? successBorder,
    Color? successOnInverse,
    Color? caution,
    Color? warning,
    Color? warningContainer,
    Color? warningBorder,
  }) => ArkenStatusColors(
    success: success ?? this.success,
    successContainer: successContainer ?? this.successContainer,
    successBorder: successBorder ?? this.successBorder,
    successOnInverse: successOnInverse ?? this.successOnInverse,
    caution: caution ?? this.caution,
    warning: warning ?? this.warning,
    warningContainer: warningContainer ?? this.warningContainer,
    warningBorder: warningBorder ?? this.warningBorder,
  );

  @override
  ArkenStatusColors lerp(ArkenStatusColors? other, double t) {
    if (other == null) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return ArkenStatusColors(
      success: mix(success, other.success),
      successContainer: mix(successContainer, other.successContainer),
      successBorder: mix(successBorder, other.successBorder),
      successOnInverse: mix(successOnInverse, other.successOnInverse),
      caution: mix(caution, other.caution),
      warning: mix(warning, other.warning),
      warningContainer: mix(warningContainer, other.warningContainer),
      warningBorder: mix(warningBorder, other.warningBorder),
    );
  }
}

/// Shorthands: `context.colors.onSurface`, `context.status.success`.
extension ArkenThemeContext on BuildContext {
  ColorScheme get colors => Theme.of(this).colorScheme;

  ArkenStatusColors get status =>
      Theme.of(this).extension<ArkenStatusColors>() ?? ArkenStatusColors.dark;
}
