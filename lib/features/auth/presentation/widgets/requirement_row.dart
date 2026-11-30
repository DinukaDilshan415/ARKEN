import 'package:material_ui/material_ui.dart';

import 'package:arken/core/theme/arken_status_colors.dart';

/// A password requirement as a pill: tinted with a check when [met],
/// outlined and muted otherwise.
class RequirementChip extends StatelessWidget {
  const RequirementChip({super.key, required this.label, required this.met});

  final String label;
  final bool met;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = context.status;
    final color = met ? s.success : c.onSurfaceVariant;
    return Semantics(
      label: '$label: ${met ? 'met' : 'not met'}',
      excludeSemantics: true,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: ShapeDecoration(
          color: met ? s.successContainer : c.surfaceContainer,
          shape: StadiumBorder(
            side: BorderSide(
              color: met ? s.successContainer : c.outlineVariant,
            ),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              met ? Icons.check_rounded : Icons.circle_outlined,
              size: met ? 18 : 14,
              color: color,
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                label,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: met ? s.success : c.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
