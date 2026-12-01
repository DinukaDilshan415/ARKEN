import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:arken/core/crypto/crypto.dart';
import 'package:arken/core/widgets/page_header.dart';
import 'package:arken/core/widgets/square_icon_button.dart';
import 'package:arken/core/widgets/toasts.dart';
import 'package:arken/features/items/data/item_providers.dart';
import 'package:arken/features/items/domain/attachment.dart';
import 'package:arken/features/items/presentation/controllers/attachment_export_actions.dart';
import 'package:arken/features/items/presentation/controllers/attachments_controller.dart';
import 'package:arken/features/items/presentation/widgets/attachment_preview.dart';
import 'package:arken/core/theme/arken_status_colors.dart';

/// Shows one attachment, decrypted into memory only. The plaintext buffer
/// (and any decoded image) is wiped when the screen closes, including when
/// the vault locks and the router leaves this page.
class AttachmentViewerScreen extends ConsumerStatefulWidget {
  const AttachmentViewerScreen({
    super.key,
    required this.itemId,
    required this.attachmentId,
  });

  final String itemId;
  final String attachmentId;

  @override
  ConsumerState<AttachmentViewerScreen> createState() =>
      _AttachmentViewerScreenState();
}

class _AttachmentViewerScreenState
    extends ConsumerState<AttachmentViewerScreen> {
  Uint8List? _bytes;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _decrypt();
  }

  Future<void> _decrypt() async {
    try {
      final bytes = await ref
          .read(attachmentRepositoryProvider)
          .open(widget.attachmentId);
      if (!mounted) {
        bytes.fillRange(0, bytes.length, 0);
        return;
      }
      setState(() => _bytes = bytes);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  @override
  void dispose() {
    final bytes = _bytes;
    _bytes = null;
    bytes?.fillRange(0, bytes.length, 0);
    super.dispose();
  }

  Future<void> _delete(Attachment attachment) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete attachment?'),
        content: Text('“${attachment.name}” will be permanently deleted.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: context.colors.error),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await ref.read(attachmentActionsProvider).delete(attachment);
    if (!mounted) return;
    showMessage(context, 'Attachment deleted');
    goBack(context);
  }

  @override
  Widget build(BuildContext context) {
    final attachments = ref.watch(itemAttachmentsProvider(widget.itemId));
    final attachment = attachments.value
        ?.where((a) => a.id == widget.attachmentId)
        .firstOrNull;

    return Scaffold(
      backgroundColor: context.colors.surfaceContainerLowest,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Row(
                children: [
                  const BackSquareButton(),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      attachment?.name ?? '',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w600),
                    ),
                  ),
                  if (attachment != null && _bytes != null) ...[
                    Builder(
                      builder: (buttonContext) => SquareIconButton(
                        icon: Icons.download_rounded,
                        tooltip: 'Save a copy',
                        onPressed: () => _export(
                          buttonContext,
                          attachment,
                          AttachmentExport.save,
                        ),
                      ),
                    ),
                    Builder(
                      builder: (buttonContext) => SquareIconButton(
                        icon: Icons.share_rounded,
                        tooltip: 'Share',
                        onPressed: () => _export(
                          buttonContext,
                          attachment,
                          AttachmentExport.share,
                        ),
                      ),
                    ),
                  ],
                  if (attachment != null)
                    SquareIconButton(
                      icon: Icons.delete_outline_rounded,
                      tooltip: 'Delete attachment',
                      color: context.colors.error,
                      onPressed: () => _delete(attachment),
                    ),
                ],
              ),
            ),
            Expanded(child: _content(attachment)),
          ],
        ),
      ),
    );
  }

  Future<void> _export(
    BuildContext buttonContext,
    Attachment attachment,
    AttachmentExport how,
  ) async {
    final bytes = _bytes;
    if (bytes == null) return;
    // Anchor for the share popover on iPad / macOS.
    final box = buttonContext.findRenderObject() as RenderBox?;
    final origin = box == null
        ? null
        : box.localToGlobal(Offset.zero) & box.size;
    await exportAttachment(
      context,
      ref,
      attachment: attachment,
      bytes: bytes,
      how: how,
      origin: origin,
    );
  }

  Widget _content(Attachment? attachment) {
    final error = _error;
    if (error != null) {
      return PreviewMessage(switch (error) {
        DecryptionFailedException() =>
          'This file is damaged or was tampered with.',
        _ => 'Could not open this file.',
      });
    }
    final bytes = _bytes;
    if (bytes == null || attachment == null) {
      return const Center(child: CircularProgressIndicator());
    }
    return AttachmentPreview(
      bytes: bytes,
      mimeType: attachment.mimeType,
      name: attachment.name,
      sourceName: 'arken-attachment:${attachment.id}',
    );
  }
}
