import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:arken/core/router/app_routes.dart';
import 'package:arken/core/widgets/toasts.dart';
import 'package:arken/features/items/presentation/controllers/attachments_controller.dart';

import 'package:arken/features/items/domain/attachment.dart';

import 'attachment_tile.dart';
import 'confirm_attachments_sheet.dart';

import 'package:arken/core/theme/arken_status_colors.dart';

/// "Attachments" card on the item detail screen: list + add button.
class AttachmentsSection extends ConsumerStatefulWidget {
  const AttachmentsSection({super.key, required this.itemId});

  final String itemId;

  @override
  ConsumerState<AttachmentsSection> createState() => _AttachmentsSectionState();
}

class _AttachmentsSectionState extends ConsumerState<AttachmentsSection> {
  var _busy = false;

  Future<void> _add() async {
    final actions = ref.read(attachmentActionsProvider);
    final picked = await actions.pick();
    if (picked.isEmpty || !mounted) return;
    final tooBig = picked.where((f) => f.size > maxAttachmentBytes).toList();
    if (tooBig.isNotEmpty) {
      showMessage(
        context,
        'Too large (max ${formatBytes(maxAttachmentBytes)}): '
        '${tooBig.map((f) => f.name).join(', ')}',
      );
    }
    final fitting = [
      for (final f in picked)
        if (f.size <= maxAttachmentBytes) f,
    ];
    // Preview and confirm before anything is encrypted.
    final chosen = fitting.isEmpty
        ? null
        : await confirmAttachments(context, fitting);
    if (chosen == null || chosen.isEmpty) {
      // Cancelled: remove the picker's plaintext copies now.
      await ref.read(attachmentPickerProvider).cleanup();
      return;
    }
    if (!mounted) {
      await ref.read(attachmentPickerProvider).cleanup();
      return;
    }
    picked
      ..clear()
      ..addAll(chosen);
    setState(() => _busy = true);
    final failed = await actions.attach(widget.itemId, picked);
    if (!mounted) return;
    setState(() => _busy = false);
    if (failed.isEmpty) {
      showSuccessToast(
        context,
        picked.length == 1 ? 'File encrypted and attached' : 'Files attached',
      );
    } else {
      showMessage(context, 'Could not attach: ${failed.join(', ')}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final attachments = ref.watch(itemAttachmentsProvider(widget.itemId));
    final list = attachments.value ?? const [];

    return Container(
      decoration: BoxDecoration(
        color: context.colors.surfaceContainer,
        borderRadius: context.shapes.card,
        border: Border.all(color: context.colors.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 8, 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    list.isEmpty
                        ? 'Attachments'
                        : 'Attachments · ${list.length}',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: context.colors.onSurfaceVariant,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: _busy ? null : _add,
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  icon: const Icon(Icons.attach_file_rounded, size: 20),
                  label: const Text('Add file'),
                ),
              ],
            ),
          ),
          if (_busy) const LinearProgressIndicator(minHeight: 2),
          if (attachments.hasError)
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 4, 20, 16),
              child: Text('Could not load attachments.'),
            )
          else if (list.isEmpty && !attachments.isLoading)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: Text(
                'PDFs and photos are encrypted and stored only on '
                'this device.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: context.colors.onSurfaceVariant,
                ),
              ),
            ),
          for (final a in list) ...[
            const Divider(height: 1),
            AttachmentTile(
              name: a.name,
              size: a.size,
              mimeType: a.mimeType,
              onTap: () =>
                  context.push(AppRoutes.attachment(widget.itemId, a.id)),
            ),
          ],
        ],
      ),
    );
  }
}
