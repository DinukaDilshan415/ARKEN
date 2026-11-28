import 'package:material_ui/material_ui.dart';

import 'package:arken/features/items/domain/item_template.dart';
import 'package:arken/features/items/domain/vault_item.dart';

import 'item_avatar.dart';

import 'package:arken/core/theme/arken_status_colors.dart';

/// List row: avatar, title, a non-secret subtitle, optional "Weak" badge.
class ItemTile extends StatelessWidget {
  const ItemTile({
    super.key,
    required this.item,
    required this.template,
    required this.onTap,
    this.weak = false,
    this.selected = false,
  });

  final VaultItem item;
  final ItemTemplate? template;
  final VoidCallback onTap;
  final bool weak;

  /// Highlighted as the item open in the detail pane (wide layout).
  final bool selected;

  /// First non-sensitive, single-line field value; never a secret.
  static String subtitleFor(VaultItem item, ItemTemplate? template) {
    if (template != null) {
      for (final f in template.fields) {
        if (f.sensitive || f.type == FieldType.multiline) continue;
        final v = item.content.fields[f.key]?.trim() ?? '';
        if (v.isNotEmpty) return v;
      }
    }
    return template?.name ?? '';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final subtitle = subtitleFor(item, template);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Semantics(
        selected: selected,
        child: Material(
          color: selected
              ? context.colors.primaryContainer
              : context.colors.surfaceContainer,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: selected
                  ? context.colors.primary
                  : context.colors.outlineVariant,
              width: selected ? 1.5 : 1,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
              child: Row(
                children: [
                  ItemAvatar(title: item.title),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (subtitle.isNotEmpty)
                          Text(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: context.colors.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (item.content.favorite)
                    Padding(
                      padding: EdgeInsets.only(left: 6),
                      child: Icon(
                        Icons.star_rounded,
                        size: 18,
                        color: context.status.warning,
                        semanticLabel: 'Favourite',
                      ),
                    ),
                  if (weak) const _WeakBadge(),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: context.colors.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _WeakBadge extends StatelessWidget {
  const _WeakBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(left: 8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: context.status.warningContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        'Weak',
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
          color: context.status.warning,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
