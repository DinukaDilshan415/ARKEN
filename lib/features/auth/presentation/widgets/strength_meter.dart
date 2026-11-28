import 'package:material_ui/material_ui.dart';

import 'package:arken/features/auth/domain/password_strength.dart';
import 'package:arken/core/theme/arken_status_colors.dart';

/// Four-segment password strength bar with a label underneath.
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
    return Semantics(
      label: strength == PasswordStrength.none
          ? 'Password strength'
          : 'Password strength: ${strength.label}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              for (var i = 0; i < 4; i++) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    height: 6,
                    decoration: BoxDecoration(
                      color: i < strength.segments
                          ? color
                          : context.colors.outlineVariant,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 22,
            child: ExcludeSemantics(
              child: Text(
                strength.label,
                style: Theme.of(context).textTheme.titleSmall
                    ?.copyWith(color: color, fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
