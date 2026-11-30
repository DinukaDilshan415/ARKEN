import 'package:material_ui/material_ui.dart';

import 'package:arken/core/theme/arken_status_colors.dart';
import 'package:arken/features/auth/domain/password_strength.dart';

/// One rounded bar that fills with strength, with the label on the right.
class StrengthMeter extends StatelessWidget {
  const StrengthMeter({super.key, required this.strength});

  final PasswordStrength strength;

  static Color colorFor(BuildContext context, PasswordStrength s) =>
      switch (s) {
        PasswordStrength.none => context.colors.outlineVariant,
        PasswordStrength.weak => context.colors.error,
        PasswordStrength.fair => context.status.caution,
        PasswordStrength.strong ||
        PasswordStrength.veryStrong => context.status.success,
      };

  @override
  Widget build(BuildContext context) {
    final color = colorFor(context, strength);
    // Never quite full, like the design: the bar keeps a little track.
    final fraction = strength.segments / 4 * 0.94;
    return Semantics(
      label: strength == PasswordStrength.none
          ? 'Password strength'
          : 'Password strength: ${strength.label}',
      child: Row(
        children: [
          Expanded(
            child: Container(
              height: 8,
              decoration: ShapeDecoration(
                color: context.colors.outlineVariant,
                shape: const StadiumBorder(),
              ),
              alignment: Alignment.centerLeft,
              child: AnimatedFractionallySizedBox(
                duration: const Duration(milliseconds: 220),
                widthFactor: fraction,
                child: DecoratedBox(
                  decoration: ShapeDecoration(
                    color: color,
                    shape: const StadiumBorder(),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 14),
          ExcludeSemantics(
            child: Text(
              strength.label,
              style: Theme.of(context).textTheme.titleSmall
                  ?.copyWith(color: color, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}
