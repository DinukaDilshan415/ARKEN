import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:arken/core/router/app_routes.dart';
import 'package:arken/core/theme/arken_status_colors.dart';
import 'package:arken/core/utils/date_format.dart';
import 'package:arken/features/items/domain/item_history.dart';
import 'package:arken/features/items/presentation/controllers/items_controller.dart';

/// "Version 2 · Changed: Password · 21 Nov 2026, 9:40 PM".
String describeVersion(ItemVersion v) => [
  'Version ${v.versionNumber}',
  if (v.changedFields.isNotEmpty) 'Changed: ${v.changedFields.join(', ')}',
  formatDateTime(v.createdAt),
].join(' · ');

/// "ARKEN keeps your last 3 versions of this item."
const historyInfoText =
    'ARKEN keeps your last ${ItemHistory.maxVersions} versions of this item.';

/// Item detail card: "Version history" with a count badge (0–3), opening
/// the history screen.
class HistoryCard extends ConsumerWidget {
  const HistoryCard({super.key, required this.itemId});

  final String itemId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final c = context.colors;
    final count = ref.watch(itemHistoryProvider(itemId)).value?.length ?? 0;
    return Material(
      color: c.surfaceContainer,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(context.shapes.cardRadius + 4),
        side: BorderSide(color: c.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push(AppRoutes.itemHistory(itemId)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 14, 16),
          child: Row(
            children: [
              Icon(Icons.history_rounded, color: c.secondary),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'History',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      historyInfoText,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: c.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              CountBadge(count: count, label: 'versions'),
              Icon(Icons.chevron_right_rounded, color: c.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}

/// Tinted pill with a number ("3"), read as "3 versions".
class CountBadge extends StatelessWidget {
  const CountBadge({super.key, required this.count, required this.label});

  final int count;
  final String label;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      container: true,
      label: '$count $label',
      excludeSemantics: true,
      child: Container(
        constraints: const BoxConstraints(minWidth: 36),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: ShapeDecoration(
          color: Color.alphaBlend(
            c.secondary.withValues(alpha: 0.13),
            c.surface,
          ),
          shape: const StadiumBorder(),
        ),
        child: Text(
          '$count',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.labelLarge
              ?.copyWith(color: c.secondary, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

/// Asks before a destructive or replacing history action.
Future<bool> confirmHistoryAction(
  BuildContext context, {
  required String title,
  required String message,
  required String confirm,
  bool destructive = false,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        TextButton(
          style: destructive
              ? TextButton.styleFrom(foregroundColor: context.colors.error)
              : null,
          onPressed: () => Navigator.pop(context, true),
          child: Text(confirm),
        ),
      ],
    ),
  );
  return ok ?? false;
}
