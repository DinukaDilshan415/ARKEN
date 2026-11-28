import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:arken/core/router/app_routes.dart';
import 'package:arken/core/router/navigation.dart';
import 'package:arken/core/utils/date_format.dart';
import 'package:arken/core/widgets/arken_logo.dart';
import 'package:arken/core/widgets/search_field.dart';
import 'package:arken/core/widgets/square_icon_button.dart';
import 'package:arken/features/auth/presentation/controllers/vault_controller.dart';
import 'package:arken/features/dashboard/presentation/widgets/category_tile.dart';
import 'package:arken/features/dashboard/presentation/widgets/expiry_banner.dart';
import 'package:arken/features/dashboard/presentation/widgets/stat_card.dart';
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
    final weak = overview.weakItemIds.length;
    final lastBackup = ref.watch(
      settingsControllerProvider.select((s) => s.lastBackupAt),
    );
    final backupDays = lastBackup == null
        ? null
        : DateTime(now.year, now.month, now.day)
              .difference(
                DateTime(
                  lastBackup.toLocal().year,
                  lastBackup.toLocal().month,
                  lastBackup.toLocal().day,
                ),
              )
              .inDays;
    final (backupValue, backupUnit) = switch (backupDays) {
      null => ('Never', ''),
      <= 0 => ('Today', ''),
      1 => ('1', ' day'),
      final d => ('$d', ' days'),
    };
    final width = MediaQuery.sizeOf(context).width;
    final columns = width < 600 ? 3 : (width < 900 ? 4 : 5);

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
          sliver: SliverList.list(
            children: [
              Row(
                children: [
                  // The desktop sidebar already shows the logo.
                  if (!isWideLayout(context)) ...[
                    const ArkenLogo(size: 30),
                    const SizedBox(width: 18),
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
                          'Your Vault',
                          style: theme.textTheme.headlineMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SquareIconButton(
                    icon: Icons.lock_outline_rounded,
                    tooltip: 'Lock vault',
                    bordered: true,
                    onPressed: () =>
                        ref.read(vaultControllerProvider.notifier).lock(),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              SearchField(
                hint: 'Search your vault',
                readOnly: true,
                onTap: () => context.go(AppRoutes.search),
              ),
              const SizedBox(height: 16),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: StatCard(
                        icon: Icons.verified_user_outlined,
                        iconColor: context.status.success,
                        label: 'Vault health',
                        value: '${overview.healthScore}',
                        unit: '/100',
                        footer: weak == 0
                            ? 'No weak passwords'
                            : '$weak weak password${weak == 1 ? '' : 's'}',
                        footerColor: weak == 0
                            ? context.status.success
                            : context.status.warning,
                        onTap: () => context.go(AppRoutes.security),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: StatCard(
                        icon: Icons.download_rounded,
                        iconColor: context.colors.secondary,
                        label: 'Last backup',
                        value: backupValue,
                        unit: backupUnit,
                        footer: 'Back up now',
                        footerColor: context.colors.secondary,
                        onTap: () => context.push(AppRoutes.backup),
                      ),
                    ),
                  ],
                ),
              ),
              if (overview.expiring.isNotEmpty) ...[
                const SizedBox(height: 16),
                ExpiryBanner(
                  expiring: overview.expiring.first,
                  moreCount: overview.expiring.length - 1,
                  onTap: () =>
                      VaultNav.item(context, overview.expiring.first.item.id),
                ),
              ],
              const SizedBox(height: 26),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Categories',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    '${overview.totalItems} '
                    '${overview.totalItems == 1 ? 'item' : 'items'}',
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: context.colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
            ],
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          sliver: SliverGrid(
            // Height follows the text scale so tiles never overflow with
            // large accessibility font sizes.
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              mainAxisExtent: 70 + MediaQuery.textScalerOf(context).scale(52),
            ),
            delegate: SliverChildListDelegate([
              for (final category in ItemCategories.all)
                CategoryTile(
                  category: category,
                  count: overview.categoryCounts[category.id] ?? 0,
                  onTap: () => VaultNav.category(context, category.id),
                ),
            ]),
          ),
        ),
      ],
    );
  }
}
