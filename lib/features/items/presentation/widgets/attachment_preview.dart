import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import 'package:arken/core/theme/arken_status_colors.dart';
import 'package:arken/features/auth/presentation/controllers/vault_controller.dart';

/// Shows a decrypted (or not yet encrypted) file from memory: PDFs in a
/// viewer, images zoomable. The owner keeps and wipes [bytes]; the decoded
/// image is evicted from the cache here.
class AttachmentPreview extends StatefulWidget {
  const AttachmentPreview({
    super.key,
    required this.bytes,
    required this.mimeType,
    required this.name,
    required this.sourceName,
  });

  final Uint8List bytes;
  final String mimeType;
  final String name;

  /// Unique per file (pdfrx caches documents by it).
  final String sourceName;

  @override
  State<AttachmentPreview> createState() => _AttachmentPreviewState();
}

class _AttachmentPreviewState extends State<AttachmentPreview> {
  MemoryImage? _image;

  @override
  void dispose() {
    _image?.evict();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.mimeType == 'application/pdf') {
      return PdfViewer.data(widget.bytes, sourceName: widget.sourceName);
    }
    if (widget.mimeType.startsWith('image/')) {
      final image = _image ??= MemoryImage(widget.bytes);
      return InteractiveViewer(
        maxScale: 6,
        child: Center(
          child: Image(
            image: image,
            semanticLabel: widget.name,
            errorBuilder: (_, _, _) =>
                const PreviewMessage('This image format can’t be shown.'),
          ),
        ),
      );
    }
    return const PreviewMessage('Preview isn’t available for this file type.');
  }
}

/// Centered muted message in place of a preview.
class PreviewMessage extends StatelessWidget {
  const PreviewMessage(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.bodyLarge
            ?.copyWith(color: context.colors.onSurfaceVariant),
      ),
    ),
  );
}

/// Closes the surrounding route (sheet, dialog or pushed page) the moment
/// the vault locks, so no file preview stays on screen over the lock
/// screen.
class CloseOnLock extends ConsumerWidget {
  const CloseOnLock({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(vaultControllerProvider.select((s) => s.isUnlocked), (
      _,
      unlocked,
    ) {
      if (!unlocked) Navigator.of(context).maybePop();
    });
    return child;
  }
}
