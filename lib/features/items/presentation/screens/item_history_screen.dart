import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:arken/core/router/app_routes.dart';
import 'package:arken/core/theme/arken_status_colors.dart';
import 'package:arken/core/widgets/page_header.dart';
import 'package:arken/core/widgets/toasts.dart';
import 'package:arken/features/items/domain/item_history.dart';
import 'package:arken/features/items/presentation/controllers/items_controller.dart';
import 'package:arken/features/items/presentation/widgets/history_widgets.dart';

/// Up to three previous versions of an item, newest first.
class ItemHistoryScreen extends ConsumerWidget {
  const ItemHistoryScreen({super.key, required this.itemId});

  final String itemId;

  Future<void> _clear(BuildContext context, WidgetRef ref) async {
    final ok = await confirmHistoryAction(
      context,
      title: 'Clear history?',
      message:
          'All previous versions of this item are deleted. The current '
          'version stays as it is.',
      confirm: 'Clear history',
      destructive: true,
    );
    if (!ok) return;
    await ref.read(itemsControllerProvider.notifier).clearHistory(itemId);
    if (context.mounted) showSuccessToast(context, 'History cleared');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final history = ref.watch(itemHistoryProvider(itemId));
    final item = ref
        .watch(itemsControllerProvider)
        .value
        ?.where((i) => i.id == itemId)
        .firstOrNull;
    final versions = history.value ?? const <ItemVersion>[];

    return Scaffold(
      body: PageBody(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: [
            Row(
              children: [
                const BackSquareButton(),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Version history',
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (item != null)
                        Text(
                          item.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyLarge?.copyWith(
                            color: context.colors.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
                CountBadge(count: versions.length, label: 'versions'),
              ],
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Icon(
                  Icons.info_outline_rounded,
                  size: 18,
                  color: context.colors.onSurfaceVariant,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    historyInfoText,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: context.colors.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (history.hasError)
              const Text('Could not load the history.')
            else if (history.isLoading && versions.isEmpty)
              const Center(child: CircularProgressIndicator())
            else if (versions.isEmpty)
              _Empty()
            else ...[
              for (final v in versions) ...[
                _VersionTile(
                  version: v,
                  onTap: () =>
                      context.push(AppRoutes.itemVersion(itemId, v.id)),
                ),
                const SizedBox(height: 10),
              ],
              const SizedBox(height: 8),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: context.colors.error,
                ),
                onPressed: () => _clear(context, ref),
                icon: const Icon(Icons.delete_sweep_outlined),
                label: const Text('Clear history'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _VersionTile extends StatelessWidget {
  const _VersionTile({required this.version, required this.onTap});

  final ItemVersion version;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = context.colors;
    return Material(
      color: c.surfaceContainer,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(context.shapes.cardRadius + 4),
        side: BorderSide(color: c.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: context.brand.hero,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  'v${version.versionNumber}',
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: context.brand.heroHighlight,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  describeVersion(version),
                  style: theme.textTheme.bodyLarge?.copyWith(height: 1.35),
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: c.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 40),
    child: Column(
      children: [
        Icon(
          Icons.history_toggle_off_rounded,
          size: 40,
          color: context.colors.onSurfaceVariant,
        ),
        const SizedBox(height: 12),
        Text(
          'No previous versions yet',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 4),
        Text(
          'Edits you save appear here.',
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: context.colors.onSurfaceVariant),
        ),
      ],
    ),
  );
}
