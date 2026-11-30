import 'package:material_ui/material_ui.dart';
import 'package:arken/core/theme/arken_status_colors.dart';

/// Round back button and the dark "Step x of y" badge used by multi-step
/// flows.
class StepHeader extends StatelessWidget {
  const StepHeader({
    super.key,
    required this.step,
    required this.totalSteps,
    this.onBack,
  });

  /// 1-based current step.
  final int step;
  final int totalSteps;

  /// Hidden when null.
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        SizedBox(
          height: 52,
          child: Row(
            children: [
              if (onBack != null)
                IconButton.filled(
                  tooltip: 'Back',
                  onPressed: onBack,
                  style: IconButton.styleFrom(
                    backgroundColor: context.colors.surfaceContainer,
                    foregroundColor: context.colors.onSurface,
                    fixedSize: const Size(52, 52),
                    shape: RoundedRectangleBorder(
                      borderRadius: context.shapes.iconButton(52),
                      side: BorderSide(color: context.colors.outlineVariant),
                    ),
                  ),
                  icon: const Icon(Icons.chevron_left_rounded),
                ),
              const Spacer(),
              DecoratedBox(
                decoration: ShapeDecoration(
                  color: context.brand.hero,
                  shape: const StadiumBorder(),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 7,
                  ),
                  child: Text(
                    'Step $step of $totalSteps',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: context.brand.heroHighlight,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
