import 'package:material_ui/material_ui.dart';

import 'package:arken/core/utils/date_format.dart';
import 'package:arken/core/widgets/arken_icons.dart';
import 'package:arken/features/items/domain/item_category.dart';
import 'package:arken/features/items/domain/vault_overview.dart';
import 'package:arken/core/theme/arken_status_colors.dart';

/// Warm banner for the soonest expiring (or expired) item.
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
      shape: RoundedRectangleBorder(borderRadius: context.shapes.card),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: context.colors.surfaceContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  expired ? Icons.error_outline_rounded : _iconFor(expiring),
                  color: expired
                      ? context.colors.error
                      : context.status.warning,
                ),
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
                        fontWeight: FontWeight.w700,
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

IconData _iconFor(ExpiringField e) =>
    categoryTileIcon(ItemCategories.forTemplate(e.item.templateId)?.id ?? '');
