import 'package:material_ui/material_ui.dart';

import 'package:arken/core/widgets/page_header.dart';
import 'package:arken/core/theme/arken_status_colors.dart';
import 'package:arken/features/items/domain/vault_item.dart';

import 'item_avatar.dart';

/// Dark header of the item detail screen: avatar, title and subtitle, the
/// favourite star, a primary "Copy …" action and Edit.
///
/// Phones ([embedded] false): full-bleed panel rounded at the bottom with a
/// back button. Desktop: a rounded card with the actions on the right.
class DetailHero extends StatelessWidget {
  const DetailHero({
    super.key,
    required this.item,
    required this.subtitle,
    required this.embedded,
    required this.onFavourite,
    required this.onEdit,
    this.historyCount = 0,
    this.onClearHistory,
    this.copyLabel,
    this.onCopy,
  });

  final VaultItem item;
  final String subtitle;
  final bool embedded;
  final VoidCallback onFavourite;
  final VoidCallback onEdit;

  /// Previous versions; "Clear history" in the menu is enabled when > 0.
  final int historyCount;
  final VoidCallback? onClearHistory;

  /// "Copy password"; hidden when the item has no secret to copy.
  final String? copyLabel;
  final VoidCallback? onCopy;

  @override
  Widget build(BuildContext context) {
    final brand = context.brand;
    final radius = Radius.circular(context.shapes.cardRadius * 1.5);
    return Container(
      decoration: BoxDecoration(
        color: brand.hero,
        borderRadius: embedded
            ? BorderRadius.all(radius)
            : BorderRadius.vertical(bottom: radius),
      ),
      padding: embedded
          ? const EdgeInsets.fromLTRB(22, 22, 22, 22)
          : const EdgeInsets.fromLTRB(20, 12, 20, 24),
      child: SafeArea(
        bottom: false,
        top: !embedded,
        child: embedded ? _wide(context) : _phone(context),
      ),
    );
  }

  Widget _phone(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          _HeroIconButton(
            icon: Icons.chevron_left_rounded,
            tooltip: 'Back',
            onPressed: () => goBack(context),
          ),
          const Spacer(),
          ..._topActions(context),
        ],
      ),
      const SizedBox(height: 18),
      _identity(context),
      const SizedBox(height: 20),
      Row(
        children: [
          if (copyLabel != null)
            Expanded(child: _copyButton(context))
          else
            const Spacer(),
          const SizedBox(width: 12),
          _HeroIconButton(
            icon: Icons.edit_outlined,
            tooltip: 'Edit',
            onPressed: onEdit,
          ),
        ],
      ),
    ],
  );

  /// Actions beside the title when there is room, below it otherwise.
  Widget _wide(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => constraints.maxWidth >= 620
        ? _wideRow(context)
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _identity(context),
              const SizedBox(height: 16),
              Row(
                children: [
                  ..._topActions(context),
                  const SizedBox(width: 10),
                  if (copyLabel != null)
                    Expanded(child: _copyButton(context))
                  else
                    const Spacer(),
                  const SizedBox(width: 10),
                  _editButton(context),
                ],
              ),
            ],
          ),
  );

  Widget _wideRow(BuildContext context) => Row(
    children: [
      Expanded(child: _identity(context)),
      const SizedBox(width: 12),
      ..._topActions(context),
      if (copyLabel != null) ...[
        const SizedBox(width: 10),
        _copyButton(context),
      ],
      const SizedBox(width: 10),
      _editButton(context),
    ],
  );

  Widget _editButton(BuildContext context) => TextButton(
    onPressed: onEdit,
    style: TextButton.styleFrom(
      backgroundColor: context.brand.heroTile,
      foregroundColor: context.brand.onHero,
      minimumSize: const Size(0, 48),
      padding: const EdgeInsets.symmetric(horizontal: 22),
      shape: context.shapes.pill
          ? const StadiumBorder()
          : RoundedRectangleBorder(borderRadius: context.shapes.control),
    ),
    child: const Text('Edit', style: TextStyle(fontWeight: FontWeight.w700)),
  );

  Widget _identity(BuildContext context) {
    final theme = Theme.of(context);
    final brand = context.brand;
    return Row(
      children: [
        ItemAvatar(title: item.title, size: embedded ? 60 : 64),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.headlineMedium?.copyWith(
                  color: brand.onHero,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (subtitle.isNotEmpty)
                Text(
                  subtitle,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: brand.heroMuted,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  /// Star, plus the "more" menu (Clear history).
  List<Widget> _topActions(BuildContext context) => [
    _star(context),
    if (onClearHistory != null) ...[
      const SizedBox(width: 8),
      _MoreMenu(historyCount: historyCount, onClearHistory: onClearHistory!),
    ],
  ];

  Widget _star(BuildContext context) {
    final fav = item.content.favorite;
    return _HeroIconButton(
      icon: fav ? Icons.star_rounded : Icons.star_outline_rounded,
      color: fav ? context.colors.tertiary : null,
      tooltip: fav ? 'Remove from favourites' : 'Add to favourites',
      onPressed: onFavourite,
    );
  }

  Widget _copyButton(BuildContext context) => FilledButton.icon(
    onPressed: onCopy,
    style: FilledButton.styleFrom(
      backgroundColor: context.colors.tertiary,
      foregroundColor: context.colors.onTertiary,
      minimumSize: Size(0, embedded ? 48 : 52),
      padding: const EdgeInsets.symmetric(horizontal: 22),
    ),
    icon: const Icon(Icons.copy_rounded),
    label: Text(copyLabel!, overflow: TextOverflow.ellipsis),
  );
}

/// Round icon button on a hero panel.
class _HeroIconButton extends StatelessWidget {
  const _HeroIconButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.color,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final Color? color;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tooltip,
    onPressed: onPressed,
    style: IconButton.styleFrom(
      backgroundColor: context.brand.heroTile,
      foregroundColor: color ?? context.brand.onHero,
      fixedSize: const Size.square(52),
      shape: RoundedRectangleBorder(
        borderRadius: context.shapes.iconButton(52),
      ),
    ),
    icon: Icon(icon, color: color),
  );
}

class _MoreMenu extends StatelessWidget {
  const _MoreMenu({required this.historyCount, required this.onClearHistory});

  final int historyCount;
  final VoidCallback onClearHistory;

  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
    tooltip: 'More',
    style: IconButton.styleFrom(
      backgroundColor: context.brand.heroTile,
      foregroundColor: context.brand.onHero,
      fixedSize: const Size.square(52),
      shape: RoundedRectangleBorder(
        borderRadius: context.shapes.iconButton(52),
      ),
    ),
    icon: Icon(Icons.more_vert_rounded, color: context.brand.onHero),
    onSelected: (value) {
      if (value == 'clear-history') onClearHistory();
    },
    itemBuilder: (context) => [
      PopupMenuItem(
        value: 'clear-history',
        enabled: historyCount > 0,
        child: const ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(Icons.delete_sweep_outlined),
          title: Text('Clear history'),
        ),
      ),
    ],
  );
}
