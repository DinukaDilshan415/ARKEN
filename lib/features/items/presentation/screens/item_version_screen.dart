import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:arken/core/security/clipboard_provider.dart';
import 'package:arken/core/theme/arken_status_colors.dart';
import 'package:arken/core/utils/date_format.dart';
import 'package:arken/core/widgets/page_header.dart';
import 'package:arken/core/widgets/toasts.dart';
import 'package:arken/features/items/data/item_providers.dart';
import 'package:arken/features/items/domain/attachment.dart';
import 'package:arken/features/items/domain/item_history.dart';
import 'package:arken/features/items/domain/item_template.dart';
import 'package:arken/features/items/domain/vault_item.dart';
import 'package:arken/features/items/presentation/controllers/items_controller.dart';
import 'package:arken/features/items/presentation/widgets/attachment_tile.dart';
import 'package:arken/features/items/presentation/widgets/detail_field_row.dart';
import 'package:arken/features/items/presentation/widgets/history_widgets.dart';

/// Names of a version's attachments (decrypted metadata only), keyed by
/// the sorted, comma-joined ids (sets compare by identity).
final _versionAttachmentsProvider =
    FutureProvider.family<List<Attachment>, String>(
      (ref, ids) =>
          ref.watch(attachmentRepositoryProvider).listByIds(ids.split(',')),
    );

String _idsKey(Set<String> ids) => (ids.toList()..sort()).join(',');

/// Read-only view of one previous version. Secrets stay masked until
/// revealed; copies clear from the clipboard like the main item's. Values
/// that differ from the current version are highlighted.
class ItemVersionScreen extends ConsumerWidget {
  const ItemVersionScreen({
    super.key,
    required this.itemId,
    required this.versionId,
  });

  final String itemId;
  final String versionId;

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

  Future<void> _restore(
    BuildContext context,
    WidgetRef ref,
    VaultItem item,
    ItemVersion version,
  ) async {
    final ok = await confirmHistoryAction(
      context,
      title: 'Restore version ${version.versionNumber}?',
      message:
          'The current version is saved in history first, so you can undo '
          'this. ARKEN keeps the last ${ItemHistory.maxVersions} versions.',
      confirm: 'Restore',
    );
    if (!ok || !context.mounted) return;
    try {
      await ref
          .read(itemsControllerProvider.notifier)
          .restoreVersion(item, version.id);
    } on Exception {
      if (context.mounted) {
        showMessage(context, 'Could not restore this version. Try again.');
      }
      return;
    }
    if (!context.mounted) return;
    showSuccessToast(context, 'Version ${version.versionNumber} restored');
    goBack(context);
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    ItemVersion version,
  ) async {
    final ok = await confirmHistoryAction(
      context,
      title: 'Delete version ${version.versionNumber}?',
      message: 'This previous version is removed for good.',
      confirm: 'Delete',
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    await ref
        .read(itemsControllerProvider.notifier)
        .deleteVersion(itemId, version.id);
    if (!context.mounted) return;
    showSuccessToast(context, 'Version deleted');
    goBack(context);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(itemHistoryProvider(itemId)).value;
    final items = ref.watch(itemsControllerProvider).value;
    final templates = ref.watch(templateMapProvider).value;
    if (history == null || items == null || templates == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final version = history.where((v) => v.id == versionId).firstOrNull;
    final item = items.where((i) => i.id == itemId).firstOrNull;
    if (version == null || item == null) {
      return const Scaffold(
        body: PageBody(
          child: Center(child: Text('This version no longer exists.')),
        ),
      );
    }
    final template = templates[item.templateId];
    return Scaffold(
      body: PageBody(
        child: _VersionBody(
          item: item,
          version: version,
          template: template,
          onCopy: (f, v) => _copy(context, ref, f, v),
          onRestore: () => _restore(context, ref, item, version),
          onDelete: () => _delete(context, ref, version),
        ),
      ),
    );
  }
}

class _VersionBody extends ConsumerWidget {
  const _VersionBody({
    required this.item,
    required this.version,
    required this.template,
    required this.onCopy,
    required this.onRestore,
    required this.onDelete,
  });

  final VaultItem item;
  final ItemVersion version;
  final ItemTemplate? template;
  final void Function(TemplateField field, String value) onCopy;
  final VoidCallback onRestore;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final c = context.colors;
    final content = version.content;
    final changed = ItemHistory.changedKeys(content, item.content);
    // Template fields first, then values the template no longer defines.
    final fields = [
      for (final f in template?.fields ?? const <TemplateField>[])
        if ((content.fields[f.key] ?? '').isNotEmpty)
          (f, content.fields[f.key]!),
      for (final MapEntry(:key, :value) in content.fields.entries)
        if (template?.fields.every((f) => f.key != key) ?? true)
          (TemplateField(key: key, label: key, type: FieldType.text), value),
    ];
    final files = version.attachmentIds.isEmpty
        ? const AsyncData(<Attachment>[])
        : ref.watch(
            _versionAttachmentsProvider(_idsKey(version.attachmentIds)),
          );

    Widget card(Widget child) => Container(
      decoration: BoxDecoration(
        color: c.surfaceContainer,
        borderRadius: BorderRadius.circular(context.shapes.cardRadius + 4),
        border: Border.all(color: c.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );

    Widget labelled(String label, Widget child, {bool isChanged = false}) =>
        Container(
          color: isChanged ? c.tertiaryContainer : null,
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text.rich(
                TextSpan(
                  text: label,
                  children: [
                    if (isChanged)
                      TextSpan(
                        text: ' · Changed',
                        style: TextStyle(
                          color: c.onTertiaryContainer,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                  ],
                ),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: c.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 4),
              child,
            ],
          ),
        );

    return ListView(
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
                    'Version ${version.versionNumber}',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    'Replaced ${formatDateTime(version.createdAt)}',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: c.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        // Read-only banner on the dark hero colour.
        Container(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
          decoration: BoxDecoration(
            color: context.brand.hero,
            borderRadius: BorderRadius.circular(context.shapes.cardRadius),
          ),
          child: Row(
            children: [
              Icon(
                Icons.visibility_outlined,
                color: context.brand.heroHighlight,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  version.changedFields.isEmpty
                      ? 'Read-only earlier version'
                      : 'Read-only · Changed afterwards: '
                            '${version.changedFields.join(', ')}',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: context.brand.onHero,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        card(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              labelled(
                'Title',
                Text(
                  content.title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                isChanged: changed.contains('title'),
              ),
              for (final (field, value) in fields) ...[
                const Divider(height: 1),
                DetailFieldRow(
                  // Reset reveal state per version.
                  key: ValueKey('${version.id}/${field.key}'),
                  field: field,
                  value: value,
                  changed: changed.contains(field.key),
                  onCopy: () => onCopy(field, value),
                ),
              ],
              // Values cleared since this version.
              for (final key in changed)
                if (!{'title', 'notes', 'tags'}.contains(key) &&
                    (content.fields[key] ?? '').isEmpty) ...[
                  const Divider(height: 1),
                  labelled(
                    template?.fields
                            .where((f) => f.key == key)
                            .firstOrNull
                            ?.label ??
                        key,
                    Text(
                      'Empty in this version',
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: c.onSurfaceVariant,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                    isChanged: true,
                  ),
                ],
            ],
          ),
        ),
        if (content.notes.isNotEmpty || changed.contains('notes')) ...[
          const SizedBox(height: 14),
          card(
            labelled(
              'Notes',
              Text(
                content.notes.isEmpty ? 'No notes' : content.notes,
                style: theme.textTheme.bodyLarge?.copyWith(height: 1.45),
              ),
              isChanged: changed.contains('notes'),
            ),
          ),
        ],
        if (version.attachmentIds.isNotEmpty) ...[
          const SizedBox(height: 14),
          card(
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
                  child: Text(
                    'Attachments in this version',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: c.onSurfaceVariant,
                    ),
                  ),
                ),
                for (final a in files.value ?? const <Attachment>[])
                  AttachmentTile(
                    name: a.name,
                    size: a.size,
                    mimeType: a.mimeType,
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 22),
        FilledButton.icon(
          onPressed: onRestore,
          icon: const Icon(Icons.restore_rounded),
          label: const Text('Restore this version'),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(foregroundColor: c.error),
          onPressed: onDelete,
          icon: const Icon(Icons.delete_outline_rounded),
          label: const Text('Delete this version'),
        ),
        const SizedBox(height: 14),
        Text(
          historyInfoText,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall?.copyWith(color: c.onSurfaceVariant),
        ),
      ],
    );
  }
}
