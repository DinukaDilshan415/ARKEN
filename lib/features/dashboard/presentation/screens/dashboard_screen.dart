import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:arken/core/router/app_routes.dart';
import 'package:arken/core/router/navigation.dart';
import 'package:arken/core/utils/date_format.dart';
import 'package:arken/core/widgets/arken_logo.dart';
import 'package:arken/core/widgets/square_icon_button.dart';
import 'package:arken/features/auth/presentation/controllers/vault_controller.dart';
import 'package:arken/features/dashboard/presentation/widgets/category_tile.dart';
import 'package:arken/features/dashboard/presentation/widgets/expiry_banner.dart';
import 'package:arken/features/dashboard/presentation/widgets/vault_summary_card.dart';
import 'package:arken/features/items/domain/item_category.dart';
import 'package:arken/features/items/domain/vault_overview.dart';
import 'package:arken/features/items/presentation/controllers/items_controller.dart';
import 'package:arken/features/settings/presentation/controllers/settings_controller.dart';
import 'package:arken/core/theme/arken_status_colors.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final overview = ref.watch(vaultOverviewProvider);
    final now = ref.watch(clockProvider)();

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 960),
            child: switch (overview) {
              AsyncData(:final value) => _Content(overview: value, now: now),
              AsyncError() => const Center(
                child: Text('Could not load your vault.'),
              ),
              _ => const Center(child: CircularProgressIndicator()),
            },
          ),
        ),
      ),
    );
  }
}

class _Content extends ConsumerWidget {
  const _Content({required this.overview, required this.now});

  final VaultOverview overview;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final lastBackupAt = ref.watch(
      settingsControllerProvider.select((s) => s.lastBackupAt),
    );
    final width = MediaQuery.sizeOf(context).width;
    final wide = isWideLayout(context);
    final columns = width < 700 ? 2 : 3;
    final categories = ref.watch(categoryCatalogProvider).visible;

    final summary = VaultSummaryCard(
      totalItems: overview.totalItems,
      healthScore: overview.healthScore,
      weakCount: overview.weakItemIds.length,
      lastBackup: lastBackupAt == null
          ? 'Never'
          : formatDaysAgo(lastBackupAt, now),
      onWeakTap: () => context.go(AppRoutes.security),
      onBackupTap: () => context.push(AppRoutes.backup),
    );

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
          sliver: SliverList.list(
            children: [
              _Header(now: now, showLogo: !wide),
              const SizedBox(height: 22),
              summary,
              if (overview.expiring.isNotEmpty) ...[
                const SizedBox(height: 16),
                ExpiryBanner(
                  expiring: overview.expiring.first,
                  moreCount: overview.expiring.length - 1,
                  onTap: () =>
                      VaultNav.item(context, overview.expiring.first.item.id),
                ),
              ],
              const SizedBox(height: 28),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Categories',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => VaultNav.category(
                      context,
                      ItemCategories.everything.id,
                    ),
                    child: Text(
                      'See all ${overview.totalItems}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
          sliver: SliverGrid(
            // Height follows the text scale so tiles never overflow with
            // large accessibility font sizes.
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              mainAxisExtent: 32 + MediaQuery.textScalerOf(context).scale(48),
            ),
            delegate: SliverChildListDelegate([
              for (final (i, category) in categories.indexed)
                CategoryTile(
                  category: category,
                  count: overview.categoryCounts[category.id] ?? 0,
                  // Checkerboard of link / accent tints, as in the design.
                  gold: (i ~/ columns + i % columns).isOdd,
                  onTap: () => VaultNav.category(context, category.id),
                ),
              NewCategoryTile(onTap: () => context.push(AppRoutes.newCategory)),
            ]),
          ),
        ),
      ],
    );
  }
}

/// Logo badge, greeting and "Your vault", with search and lock buttons.
class _Header extends ConsumerWidget {
  const _Header({required this.now, required this.showLogo});

  final DateTime now;

  /// The desktop sidebar already shows the logo.
  final bool showLogo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return Row(
      children: [
        if (showLogo) ...[
          Container(
            width: 56,
            height: 56,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: context.brand.hero,
              shape: BoxShape.circle,
            ),
            child: const ArkenLogo(size: 24, onHero: true),
          ),
          const SizedBox(width: 14),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                greetingFor(now),
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: context.colors.onSurfaceVariant,
                ),
              ),
              Text(
                'Your vault',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
        SquareIconButton(
          icon: Icons.search_rounded,
          tooltip: 'Search',
          bordered: true,
          onPressed: () => context.go(AppRoutes.search),
        ),
        const SizedBox(width: 10),
        SquareIconButton(
          icon: Icons.lock_outline_rounded,
          tooltip: 'Lock vault',
          bordered: true,
          onPressed: () => ref.read(vaultControllerProvider.notifier).lock(),
        ),
      ],
    );
  }
}
