import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import 'package:arken/core/theme/arken_status_colors.dart';
import 'package:arken/core/widgets/square_icon_button.dart';
import 'package:arken/features/items/data/attachment_picker.dart';
import 'package:arken/features/items/domain/attachment.dart';
import 'package:arken/features/items/presentation/widgets/attachment_preview.dart';

/// Full-screen preview of a file picked but not attached yet, read into
/// memory only (wiped when closed). Closes itself if the vault locks.
class PickedFilePreviewScreen extends StatefulWidget {
  const PickedFilePreviewScreen({super.key, required this.file});

  final PickedAttachment file;

  /// Opens the preview over the current screen.
  static Future<void> open(BuildContext context, PickedAttachment file) =>
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          fullscreenDialog: true,
          builder: (_) => PickedFilePreviewScreen(file: file),
        ),
      );

  @override
  State<PickedFilePreviewScreen> createState() =>
      _PickedFilePreviewScreenState();
}

class _PickedFilePreviewScreenState extends State<PickedFilePreviewScreen> {
  Uint8List? _bytes;
  var _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final bytes = await widget.file.readAll();
      if (!mounted) {
        bytes.fillRange(0, bytes.length, 0);
        return;
      }
      setState(() => _bytes = bytes);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  void dispose() {
    final bytes = _bytes;
    _bytes = null;
    bytes?.fillRange(0, bytes.length, 0);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final file = widget.file;
    final bytes = _bytes;
    return CloseOnLock(
      child: Scaffold(
        backgroundColor: context.colors.surfaceContainerLowest,
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                child: Row(
                  children: [
                    SquareIconButton(
                      icon: Icons.close_rounded,
                      tooltip: 'Close preview',
                      bordered: true,
                      size: 52,
                      onPressed: () => Navigator.of(context).pop(),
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
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w600),
                          ),
                          Text(
                            'Not saved yet · ${formatBytes(file.size)}',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  color: context.colors.onSurfaceVariant,
                                ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: _failed
                    ? const PreviewMessage('Could not read this file.')
                    : bytes == null
                    ? const Center(child: CircularProgressIndicator())
                    : AttachmentPreview(
                        bytes: bytes,
                        mimeType: file.mimeType,
                        name: file.name,
                        sourceName: 'arken-picked:${identityHashCode(file)}',
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
