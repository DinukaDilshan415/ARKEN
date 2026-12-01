import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:arken/core/router/app_routes.dart';
import 'package:arken/core/theme/arken_status_colors.dart';
import 'package:arken/core/widgets/arken_icons.dart';
import 'package:arken/core/widgets/page_header.dart';
import 'package:arken/core/widgets/toasts.dart';
import 'package:arken/features/items/domain/item_category.dart';
import 'package:arken/features/items/presentation/controllers/categories_controller.dart';
import 'package:arken/features/items/presentation/controllers/items_controller.dart';
import 'package:arken/features/settings/presentation/widgets/settings_tile.dart';

/// Settings → Categories: create your own categories, edit them, and show
/// or hide any category on the dashboard and in the sidebar. Hiding never
/// touches items: they stay in "All items" and search.
class ManageCategoriesScreen extends ConsumerWidget {
  const ManageCategoriesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final catalog = ref.watch(categoryCatalogProvider);
    final counts = ref.watch(vaultOverviewProvider).value?.categoryCounts;
    final custom = catalog.custom;

    Widget tile(ItemCategory c) => _CategoryRow(
      category: c,
      count: counts?[c.id],
      shown: !catalog.isHidden(c.id),
    );

    return Scaffold(
      body: PageBody(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          children: [
            Row(
              children: [
                const BackSquareButton(),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    'Categories',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Hidden categories leave the dashboard and sidebar. Their '
              'items stay in All items and search.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: context.colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: () => context.push(AppRoutes.newCategory),
              icon: const Icon(Icons.add_rounded),
              label: const Text('New category'),
            ),
            const SizedBox(height: 28),
            if (custom.isNotEmpty) ...[
              SettingsSection(
                title: 'Your categories',
                children: [for (final c in custom) tile(c)],
              ),
              const SizedBox(height: 28),
            ],
            SettingsSection(
              title: 'Built-in',
              children: [
                for (final c in catalog.all)
                  if (!c.isCustom) tile(c),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// A category with its item count and a show/hide switch. Custom ones
/// open the editor when tapped.
class _CategoryRow extends ConsumerWidget {
  const _CategoryRow({
    required this.category,
    required this.count,
    required this.shown,
  });

  final ItemCategory category;
  final int? count;
  final bool shown;

  Future<void> _toggle(BuildContext context, WidgetRef ref, bool show) async {
    try {
      await ref
          .read(categoriesControllerProvider)
          .setHidden(category.id, hidden: !show);
    } catch (_) {
      if (context.mounted) showMessage(context, 'Could not save. Try again.');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final n = count;
    final items = n == null ? null : '$n ${n == 1 ? 'item' : 'items'}';
    return SettingsTile(
      icon: categoryIcon(category),
      title: category.name,
      subtitle: [?items, if (!shown) 'Hidden'].join(' · '),
      onTap: category.isCustom
          ? () => context.push(AppRoutes.editCategory(category.id))
          : null,
      trailing: Switch(
        value: shown,
        onChanged: (v) => _toggle(context, ref, v),
      ),
    );
  }
}
