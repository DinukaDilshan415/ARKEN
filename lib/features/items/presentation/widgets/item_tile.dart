import 'package:material_ui/material_ui.dart';

import 'package:arken/core/theme/arken_status_colors.dart';
import 'package:arken/features/items/domain/item_template.dart';
import 'package:arken/features/items/domain/vault_item.dart';

import 'item_avatar.dart';

/// List row: avatar, title, a non-secret subtitle, optional "Weak" badge.
/// Rows sit together inside one card (see [ItemListCard]).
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
    final c = context.colors;
    final subtitle = subtitleFor(item, template);
    return Semantics(
      selected: selected,
      child: Material(
        color: selected ? c.surface : Colors.transparent,
        borderRadius: context.shapes.card,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            child: Row(
              children: [
                ItemAvatar(title: item.title, size: 48),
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
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (subtitle.isNotEmpty)
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: c.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
                if (item.content.favorite)
                  Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: Icon(
                      Icons.star_rounded,
                      size: 18,
                      color: c.tertiary,
                      semanticLabel: 'Favourite',
                    ),
                  ),
                if (weak) const StatusPill('Weak'),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Small warm pill ("Weak", "12 days ago").
class StatusPill extends StatelessWidget {
  const StatusPill(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(left: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: ShapeDecoration(
        color: context.status.warningContainer,
        shape: const StadiumBorder(),
      ),
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
          color: context.status.warning,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// One card holding a lazily built list of [ItemTile]s.
class ItemListCard extends StatelessWidget {
  const ItemListCard({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
  });

  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return DecoratedSliver(
      decoration: BoxDecoration(
        color: c.surfaceContainer,
        borderRadius: BorderRadius.circular(context.shapes.cardRadius + 4),
        border: Border.all(color: c.outlineVariant),
      ),
      sliver: SliverPadding(
        padding: const EdgeInsets.all(8),
        sliver: SliverList.builder(
          itemCount: itemCount,
          itemBuilder: itemBuilder,
        ),
      ),
    );
  }
}
