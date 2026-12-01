import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:arken/core/router/app_routes.dart';
import 'package:arken/core/router/navigation.dart';
import 'package:arken/core/widgets/arken_icons.dart';
import 'package:arken/core/widgets/arken_logo.dart';
import 'package:arken/features/auth/presentation/controllers/vault_controller.dart';
import 'package:arken/features/items/domain/item_category.dart';
import 'package:arken/features/items/presentation/controllers/items_controller.dart';
import 'package:arken/core/theme/arken_status_colors.dart';

/// Desktop navigation: New item, sections, every category with its count,
/// and Lock. Icons only below [compactSidebarBelow].
///
/// [selected] is a route path ("/dashboard", "/settings") or a category id
/// prefixed with "category:".
class AppSidebar extends ConsumerWidget {
  const AppSidebar({super.key, required this.selected});

  final String selected;

  static const wideWidth = 248.0;
  static const compactWidth = 76.0;

  static String categoryKey(String id) => 'category:$id';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final compact = MediaQuery.sizeOf(context).width < compactSidebarBelow;
    final overview = ref.watch(vaultOverviewProvider).value;
    final categories = ref.watch(categoryCatalogProvider).visible;

    Widget entry({
      required String key,
      required IconData icon,
      required String label,
      required VoidCallback onTap,
      int? count,
    }) => _SidebarEntry(
      icon: icon,
      label: label,
      count: count,
      selected: selected == key,
      compact: compact,
      onTap: onTap,
    );

    return Container(
      width: compact ? compactWidth : wideWidth,
      // Dark hero panel in every palette and brightness.
      color: context.brand.hero,
      child: SafeArea(
        right: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(compact ? 0 : 20, 22, 12, 18),
              child: Row(
                mainAxisAlignment: compact
                    ? MainAxisAlignment.center
                    : MainAxisAlignment.start,
                children: [
                  const ArkenLogo(size: 26, onHero: true),
                  if (!compact) ...[
                    const SizedBox(width: 12),
                    Text(
                      'ARKEN',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: context.brand.onHero,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 4,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: compact ? 12 : 16),
              child: compact
                  ? IconButton.filled(
                      tooltip: 'New item',
                      onPressed: () => VaultNav.add(context),
                      style: IconButton.styleFrom(
                        backgroundColor: context.colors.primary,
                        fixedSize: const Size(52, 48),
                        shape: RoundedRectangleBorder(
                          borderRadius: context.shapes.small,
                        ),
                      ),
                      icon: const Icon(Icons.add_rounded),
                    )
                  : FilledButton.icon(
                      onPressed: () => VaultNav.add(context),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(46),
                      ),
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('New item'),
                    ),
            ),
            const SizedBox(height: 14),
            Expanded(
              child: ListView(
                padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 12),
                children: [
                  entry(
                    key: AppRoutes.dashboard,
                    icon: Icons.home_outlined,
                    label: 'Overview',
                    onTap: () => context.go(AppRoutes.dashboard),
                  ),
                  entry(
                    key: AppRoutes.search,
                    icon: Icons.search_rounded,
                    label: 'Search',
                    onTap: () => context.go(AppRoutes.search),
                  ),
                  _SectionLabel('Vault', compact: compact),
                  entry(
                    key: categoryKey(ItemCategories.everything.id),
                    icon: arkenIcon(ItemCategories.everything.icon),
                    label: ItemCategories.everything.name,
                    count: overview?.totalItems,
                    onTap: () => VaultNav.category(
                      context,
                      ItemCategories.everything.id,
                    ),
                  ),
                  for (final c in categories)
                    entry(
                      key: categoryKey(c.id),
                      icon: arkenIcon(c.icon),
                      label: c.name,
                      count: overview?.categoryCounts[c.id],
                      onTap: () => VaultNav.category(context, c.id),
                    ),
                ],
              ),
            ),
            // Pinned: always reachable, however short the window.
            Divider(height: 1, color: context.brand.heroTile),
            Padding(
              padding: EdgeInsets.all(compact ? 10 : 12),
              child: Column(
                children: [
                  entry(
                    key: AppRoutes.security,
                    icon: Icons.shield_outlined,
                    label: 'Security',
                    onTap: () => context.go(AppRoutes.security),
                  ),
                  entry(
                    key: AppRoutes.settings,
                    icon: Icons.settings_outlined,
                    label: 'Settings',
                    onTap: () => context.go(AppRoutes.settings),
                  ),
                  _SidebarEntry(
                    icon: Icons.lock_outline_rounded,
                    label: 'Lock vault',
                    selected: false,
                    compact: compact,
                    onTap: () =>
                        ref.read(vaultControllerProvider.notifier).lock(),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text, {required this.compact});
  final String text;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    if (compact) {
      return Divider(
        height: 24,
        indent: 12,
        endIndent: 12,
        color: context.brand.heroTile,
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 18, 12, 6),
      child: Text(
        text.toUpperCase(),
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: context.brand.heroMuted,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.6,
        ),
      ),
    );
  }
}

class _SidebarEntry extends StatelessWidget {
  const _SidebarEntry({
    required this.icon,
    required this.label,
    required this.selected,
    required this.compact,
    required this.onTap,
    this.count,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final bool compact;
  final VoidCallback onTap;
  final int? count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brand = context.brand;
    final color = selected ? brand.onHeroSelected : brand.onHero;
    final muted = selected
        ? brand.onHeroSelected.withValues(alpha: 0.7)
        : brand.heroMuted;
    final iconColor = selected ? context.colors.secondary : brand.heroMuted;
    final tile = Material(
      color: selected ? brand.heroSelected : Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: context.shapes.small),
      child: InkWell(
        borderRadius: context.shapes.small,
        onTap: onTap,
        child: SizedBox(
          height: 42,
          child: compact
              ? Center(child: Icon(icon, color: iconColor))
              : Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    children: [
                      Icon(icon, size: 20, color: iconColor),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyLarge?.copyWith(
                            color: color,
                            fontWeight: selected
                                ? FontWeight.w600
                                : FontWeight.w400,
                          ),
                        ),
                      ),
                      if (count != null)
                        Text(
                          '$count',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: muted,
                          ),
                        ),
                    ],
                  ),
                ),
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Semantics(
        selected: selected,
        button: true,
        label: count == null ? label : '$label, $count',
        excludeSemantics: true,
        child: compact ? Tooltip(message: label, child: tile) : tile,
      ),
    );
  }
}
