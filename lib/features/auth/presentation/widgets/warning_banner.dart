import 'package:material_ui/material_ui.dart';
import 'package:arken/core/theme/arken_status_colors.dart';

/// Amber callout for irreversible consequences.
class WarningBanner extends StatelessWidget {
  const WarningBanner({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: context.status.warningContainer,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.status.warningBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.warning_amber_rounded,
            color: context.status.warning,
            size: 26,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: context.status.warning, height: 1.5),
            ),
          ),
        ],
      ),
    );
  }
}
