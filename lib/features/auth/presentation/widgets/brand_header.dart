import 'package:material_ui/material_ui.dart';

import 'package:arken/core/widgets/arken_logo.dart';
import 'package:arken/core/theme/arken_status_colors.dart';

/// Logo, ARKEN wordmark and tagline for the unlock screen.
class BrandHeader extends StatelessWidget {
  const BrandHeader({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const ArkenLogo(size: 80),
        const SizedBox(height: 32),
        Text(
          'ARKEN',
          style: theme.textTheme.displaySmall?.copyWith(
            fontWeight: FontWeight.w700,
            letterSpacing: 14,
          ),
        ),
        SizedBox(height: 20),
        Text.rich(
          TextSpan(
            text: 'Everything important. ',
            children: [
              TextSpan(
                text: 'Protected.',
                style: TextStyle(
                  color: context.colors.secondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          textAlign: TextAlign.center,
          style: theme.textTheme.titleMedium?.copyWith(
            color: context.colors.onSurface.withValues(alpha: 0.85),
            fontWeight: FontWeight.w400,
          ),
        ),
      ],
    );
  }
}
