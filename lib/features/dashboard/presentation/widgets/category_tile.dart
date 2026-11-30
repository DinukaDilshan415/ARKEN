import 'package:material_ui/material_ui.dart';

import 'package:arken/core/theme/arken_status_colors.dart';
import 'package:arken/core/widgets/arken_icons.dart';
import 'package:arken/features/items/domain/item_category.dart';

/// Dashboard category card: a tinted icon badge, the name and item count.
/// Tiles alternate between the link and accent tints ([gold] = accent).
class CategoryTile extends StatelessWidget {
  const CategoryTile({
    super.key,
    required this.category,
    required this.count,
    required this.onTap,
    this.gold = false,
  });

  final ItemCategory category;
  final int count;
  final VoidCallback onTap;
  final bool gold;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = context.colors;
    final items = '$count ${count == 1 ? 'item' : 'items'}';
    return Semantics(
      button: true,
      label: '${category.name}, $items',
      excludeSemantics: true,
      child: Material(
        color: c.surfaceContainer,
        shape: RoundedRectangleBorder(
          borderRadius: context.shapes.card,
          side: BorderSide(color: c.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            child: Row(
              children: [
                CategoryBadge(categoryId: category.id, gold: gold, size: 44),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Shrinks rather than truncating "Passwords".
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          category.name,
                          maxLines: 1,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Text(
                        items,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: c.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Round tinted badge with a category's icon.
class CategoryBadge extends StatelessWidget {
  const CategoryBadge({
    super.key,
    required this.categoryId,
    this.gold = false,
    this.size = 48,
  });

  final String categoryId;
  final bool gold;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final background = gold
        ? c.tertiaryContainer
        : Color.alphaBlend(c.secondary.withValues(alpha: 0.13), c.surface);
    final foreground = gold ? c.onTertiaryContainer : c.secondary;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: background, shape: BoxShape.circle),
      child: Icon(
        categoryTileIcon(categoryId),
        size: size * 0.5,
        color: foreground,
      ),
    );
  }
}
