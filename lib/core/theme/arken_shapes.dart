import 'dart:ui' show lerpDouble;

import 'package:material_ui/material_ui.dart';

/// Corner radii for the current palette: Midnight Blue uses 14 px corners
/// everywhere, Emerald Vault uses 24 px cards and pill-shaped controls.
/// Read with `context.shapes`; widgets never hard-code card radii.
@immutable
class ArkenShapes extends ThemeExtension<ArkenShapes> {
  const ArkenShapes({
    required this.cardRadius,
    required this.controlRadius,
    required this.smallRadius,
  });

  /// Cards, panels, sheets, toasts.
  final double cardRadius;

  /// Buttons and text fields (a large value means a pill).
  final double controlRadius;

  /// Small tiles inside cards: key groups, badges, sidebar entries.
  final double smallRadius;

  static const midnight = ArkenShapes(
    cardRadius: 14,
    controlRadius: 14,
    smallRadius: 10,
  );

  static const emerald = ArkenShapes(
    cardRadius: 24,
    controlRadius: pillRadius,
    smallRadius: 16,
  );

  /// Big enough to turn any control into a stadium/pill.
  static const pillRadius = 999.0;

  bool get pill => controlRadius >= pillRadius;

  BorderRadius get card => BorderRadius.circular(cardRadius);
  BorderRadius get control => BorderRadius.circular(controlRadius);
  BorderRadius get small => BorderRadius.circular(smallRadius);

  /// Radius for a square icon button of [size]: round with pills, a soft
  /// square otherwise.
  BorderRadius iconButton(double size) =>
      BorderRadius.circular(pill ? size / 2 : size * 0.28);

  @override
  ArkenShapes copyWith({
    double? cardRadius,
    double? controlRadius,
    double? smallRadius,
  }) => ArkenShapes(
    cardRadius: cardRadius ?? this.cardRadius,
    controlRadius: controlRadius ?? this.controlRadius,
    smallRadius: smallRadius ?? this.smallRadius,
  );

  @override
  ArkenShapes lerp(ArkenShapes? other, double t) {
    if (other == null) return this;
    return ArkenShapes(
      cardRadius: lerpDouble(cardRadius, other.cardRadius, t)!,
      controlRadius: lerpDouble(controlRadius, other.controlRadius, t)!,
      smallRadius: lerpDouble(smallRadius, other.smallRadius, t)!,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ArkenShapes &&
      other.cardRadius == cardRadius &&
      other.controlRadius == controlRadius &&
      other.smallRadius == smallRadius;

  @override
  int get hashCode => Object.hash(cardRadius, controlRadius, smallRadius);
}
