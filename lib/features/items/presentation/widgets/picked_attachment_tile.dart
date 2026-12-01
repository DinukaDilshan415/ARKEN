import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import 'package:arken/core/theme/arken_status_colors.dart';
import 'package:arken/features/items/data/attachment_picker.dart';
import 'package:arken/features/items/domain/attachment.dart';
import 'package:arken/features/items/presentation/screens/picked_file_preview_screen.dart';

/// A picked file waiting to be attached: a thumbnail (images) or type
/// badge (PDFs), name and size. Tap to preview; [onRemove] drops it.
class PickedAttachmentTile extends StatefulWidget {
  const PickedAttachmentTile({super.key, required this.file, this.onRemove});

  final PickedAttachment file;
  final VoidCallback? onRemove;

  /// Thumbnails are only made for images up to this size.
  static const thumbnailMaxBytes = 20 * 1024 * 1024;

  @override
  State<PickedAttachmentTile> createState() => _PickedAttachmentTileState();
}

class _PickedAttachmentTileState extends State<PickedAttachmentTile> {
  Uint8List? _bytes;
  ResizeImage? _image;

  bool get _isImage => widget.file.mimeType.startsWith('image/');

  @override
  void initState() {
    super.initState();
    if (_isImage &&
        widget.file.size <= PickedAttachmentTile.thumbnailMaxBytes) {
      _load();
    }
  }

  Future<void> _load() async {
    try {
      final bytes = await widget.file.readAll();
      if (!mounted) {
        bytes.fillRange(0, bytes.length, 0);
        return;
      }
      setState(() {
        _bytes = bytes;
        _image = ResizeImage(MemoryImage(bytes), width: 168);
      });
    } catch (_) {
      // No thumbnail; the type icon stays.
    }
  }

  @override
  void dispose() {
    _image?.evict();
    final bytes = _bytes;
    _bytes = null;
    bytes?.fillRange(0, bytes.length, 0);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = context.colors;
    final file = widget.file;
    final isPdf = file.mimeType == 'application/pdf';
    final image = _image;
    return InkWell(
      onTap: () => PickedFilePreviewScreen.open(context, file),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: context.shapes.small,
                border: Border.all(color: c.outlineVariant),
              ),
              clipBehavior: Clip.antiAlias,
              child: image != null
                  ? Image(
                      image: image,
                      fit: BoxFit.cover,
                      excludeFromSemantics: true,
                      errorBuilder: (_, _, _) =>
                          Icon(Icons.image_outlined, color: c.secondary),
                    )
                  : Icon(
                      isPdf
                          ? Icons.picture_as_pdf_outlined
                          : Icons.image_outlined,
                      color: isPdf ? c.error : c.secondary,
                    ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    file.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    '${isPdf ? 'PDF' : 'Image'} · ${formatBytes(file.size)} '
                    '· Tap to preview',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: c.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            if (widget.onRemove != null)
              IconButton(
                tooltip: 'Remove ${file.name}',
                icon: const Icon(Icons.close_rounded),
                onPressed: widget.onRemove,
              ),
          ],
        ),
      ),
    );
  }
}
