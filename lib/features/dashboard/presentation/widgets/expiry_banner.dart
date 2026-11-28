import 'package:material_ui/material_ui.dart';

import 'package:arken/core/utils/date_format.dart';
import 'package:arken/features/items/domain/vault_overview.dart';
import 'package:arken/core/theme/arken_status_colors.dart';

/// Amber banner for the soonest expiring (or expired) item.
class ExpiryBanner extends StatelessWidget {
  const ExpiryBanner({
    super.key,
    required this.expiring,
    required this.moreCount,
    required this.onTap,
  });

  final ExpiringField expiring;

  /// Other expiring entries not shown.
  final int moreCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final expired = expiring.daysLeft < 0;
    final more = moreCount > 0 ? ' · +$moreCount more' : '';
    return Material(
      color: context.status.warningContainer,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: context.status.warningBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 12, 16),
          child: Row(
            children: [
              Icon(
                expired ? Icons.error_outline_rounded : Icons.schedule_rounded,
                color: expired ? context.colors.error : context.status.warning,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      expiring.item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      '${describeExpiry(expiring.daysLeft)}$more',
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: expired
                            ? context.colors.error
                            : context.status.warning,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: context.colors.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
