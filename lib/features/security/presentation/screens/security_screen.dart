import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:arken/core/router/navigation.dart';
import 'package:arken/core/widgets/page_header.dart';
import 'package:arken/features/items/domain/vault_item.dart';
import 'package:arken/features/items/presentation/controllers/items_controller.dart';
import 'package:arken/features/items/presentation/widgets/item_tile.dart';
import 'package:arken/core/theme/arken_status_colors.dart';

/// Security tab: health score and the items that need attention.
class SecurityScreen extends ConsumerWidget {
  const SecurityScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final overview = ref.watch(vaultOverviewProvider).value;
    final items = ref.watch(itemsControllerProvider).value ?? const [];
    final templates = ref.watch(templateMapProvider).value ?? const {};
    if (overview == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final weak = items.where((i) => overview.weakItemIds.contains(i.id));
    final reused = items.where((i) => overview.reusedItemIds.contains(i.id));

    Widget section(String title, Iterable<VaultItem> items) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 24),
        Text(
          title,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 10),
        for (final item in items)
          ItemTile(
            item: item,
            template: templates[item.templateId],
            weak: overview.weakItemIds.contains(item.id),
            onTap: () => VaultNav.item(context, item.id),
          ),
      ],
    );

    return Scaffold(
      body: PageBody(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              'Security',
              style: theme.textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 16),
            Text.rich(
              TextSpan(
                text: '${overview.healthScore}',
                style: theme.textTheme.displaySmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
                children: [
                  TextSpan(
                    text: '/100 vault health',
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: context.colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            if (weak.isEmpty && reused.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Text(
                  'No weak or reused passwords. Nice work.',
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: context.status.success,
                  ),
                ),
              ),
            if (weak.isNotEmpty) section('Weak passwords', weak),
            if (reused.isNotEmpty) section('Reused passwords', reused),
          ],
        ),
      ),
    );
  }
}
