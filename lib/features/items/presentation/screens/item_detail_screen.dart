import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:arken/core/router/navigation.dart';
import 'package:arken/core/security/clipboard_provider.dart';
import 'package:arken/core/utils/date_format.dart';
import 'package:arken/core/widgets/page_header.dart';
import 'package:arken/core/widgets/square_icon_button.dart';
import 'package:arken/core/widgets/toasts.dart';
import 'package:arken/features/items/domain/item_category.dart';
import 'package:arken/features/items/domain/item_template.dart';
import 'package:arken/features/items/domain/vault_item.dart';
import 'package:arken/features/items/presentation/controllers/items_controller.dart';
import 'package:arken/features/items/presentation/widgets/attachments_section.dart';
import 'package:arken/features/items/presentation/widgets/detail_field_row.dart';
import 'package:arken/features/items/presentation/widgets/item_avatar.dart';
import 'package:arken/features/items/presentation/widgets/vault_workspace.dart';
import 'package:arken/core/theme/arken_status_colors.dart';

class ItemDetailScreen extends ConsumerWidget {
  const ItemDetailScreen({super.key, required this.itemId, this.inCategory});

  final String itemId;

  /// Wide layout: the list shown next to the item (see `listCategoryFor`).
  final String? inCategory;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(itemsControllerProvider).value;
    final templates = ref.watch(templateMapProvider).value;

    if (items == null || templates == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final wide = isWideLayout(context);
    final item = items.where((i) => i.id == itemId).firstOrNull;
    if (item == null) {
      return wide
          ? const VaultWorkspace(
              category: ItemCategories.everything,
              detail: _Missing(),
            )
          : const Scaffold(body: PageBody(child: _Missing()));
    }
    final detail = _Detail(
      item: item,
      template: templates[item.templateId],
      embedded: wide,
      inCategory: inCategory,
    );
    if (!wide) return detail;
    return VaultWorkspace(
      category: listCategoryFor(inCategory, item.templateId),
      selectedItemId: item.id,
      detail: detail,
    );
  }
}

class _Detail extends ConsumerWidget {
  const _Detail({
    required this.item,
    required this.template,
    required this.embedded,
    this.inCategory,
  });

  final String? inCategory;

  final VaultItem item;
  final ItemTemplate? template;

  /// In the wide layout's detail pane: no back button, no own Scaffold.
  final bool embedded;

  Future<void> _copy(
    BuildContext context,
    WidgetRef ref,
    TemplateField field,
    String value,
  ) async {
    await ref.read(clipboardServiceProvider).copy(value);
    if (context.mounted) {
      showSuccessToast(context, '${field.label} copied · clears in 30s');
    }
  }

  Future<void> _trash(BuildContext context, WidgetRef ref) async {
    final controller = ref.read(itemsControllerProvider.notifier);
    await controller.moveToTrash(item.id);
    if (!context.mounted) return;
    showSuccessToast(
      context,
      '“${item.title}” moved to trash',
      action: SnackBarAction(
        label: 'Undo',
        onPressed: () => controller.restore(item.id),
      ),
    );
    VaultNav.leaveItem(
      context,
      templateId: item.templateId,
      inCategory: inCategory,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final category = ItemCategories.forTemplate(item.templateId);
    final subtitle = [?template?.name, ?category?.name].join(' · ');
    final fields = [
      for (final f in template?.fields ?? const <TemplateField>[])
        if ((item.content.fields[f.key] ?? '').isNotEmpty)
          (f, item.content.fields[f.key]!),
    ];
    final edited = item.updatedAt.isAfter(item.createdAt);

    final trash = Center(
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: _TrashButton(onPressed: () => _trash(context, ref)),
      ),
    );
    final content = ListView(
      padding: EdgeInsets.fromLTRB(
        embedded ? 28 : 20,
        embedded ? 24 : 16,
        embedded ? 28 : 20,
        16,
      ),
      children: [
        Row(
          children: [
            if (!embedded) const BackSquareButton(),
            const Spacer(),
            SquareIconButton(
              icon: item.content.favorite
                  ? Icons.star_rounded
                  : Icons.star_outline_rounded,
              color: item.content.favorite
                  ? context.status.warning
                  : context.colors.onSurfaceVariant,
              tooltip: item.content.favorite
                  ? 'Remove from favourites'
                  : 'Add to favourites',
              bordered: true,
              background: context.colors.surface,
              onPressed: () => ref
                  .read(itemsControllerProvider.notifier)
                  .toggleFavorite(item),
            ),
            const SizedBox(width: 12),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 48),
                padding: const EdgeInsets.symmetric(horizontal: 20),
              ),
              onPressed: () =>
                  VaultNav.edit(context, item.id, inCategory: inCategory),
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Edit'),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            ItemAvatar(title: item.title, size: 60),
            const SizedBox(width: 18),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (subtitle.isNotEmpty)
                    Text(
                      subtitle,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: context.colors.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        if (fields.isNotEmpty)
          _Card(
            child: Column(
              children: [
                for (final (i, (field, value)) in fields.indexed) ...[
                  if (i > 0) const Divider(height: 1),
                  DetailFieldRow(
                    field: field,
                    value: value,
                    onCopy: () => _copy(context, ref, field, value),
                  ),
                ],
              ],
            ),
          ),
        if (item.content.notes.isNotEmpty) ...[
          const SizedBox(height: 16),
          _Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Notes',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: context.colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    item.content.notes,
                    style: theme.textTheme.bodyLarge?.copyWith(height: 1.45),
                  ),
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 16),
        AttachmentsSection(itemId: item.id),
        const SizedBox(height: 16),
        Text(
          'Created ${formatDate(item.createdAt)}'
          '${edited ? ' · Edited ${formatDate(item.updatedAt)}' : ''}',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: context.colors.onSurfaceVariant,
          ),
        ),
      ],
    );

    if (embedded) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: content,
              ),
            ),
          ),
          trash,
        ],
      );
    }
    return Scaffold(
      // As the bottom bar, toasts (e.g. "copied") float above it.
      bottomNavigationBar: SafeArea(child: trash),
      body: PageBody(child: content),
    );
  }
}

class _TrashButton extends StatelessWidget {
  const _TrashButton({required this.onPressed});
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
    child: OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        backgroundColor: context.colors.surface,
        foregroundColor: context.colors.error,
        side: BorderSide(color: context.colors.error.withValues(alpha: 0.3)),
      ),
      onPressed: onPressed,
      icon: const Icon(Icons.delete_outline_rounded),
      label: const Text('Move to trash'),
    ),
  );
}

class _Card extends StatelessWidget {
  const _Card({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: context.colors.surfaceContainer,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: context.colors.outlineVariant),
    ),
    child: child,
  );
}

class _Missing extends StatelessWidget {
  const _Missing();

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text('This item no longer exists.'),
        const SizedBox(height: 12),
        TextButton(
          onPressed: () => goBack(context),
          child: const Text('Go back'),
        ),
      ],
    ),
  );
}
