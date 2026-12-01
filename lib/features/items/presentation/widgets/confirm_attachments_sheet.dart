import 'package:material_ui/material_ui.dart';

import 'package:arken/core/theme/arken_status_colors.dart';
import 'package:arken/features/items/data/attachment_picker.dart';
import 'package:arken/features/items/presentation/widgets/attachment_preview.dart';
import 'package:arken/features/items/presentation/widgets/picked_attachment_tile.dart';

/// Shows the picked [files] (tap one to preview it, remove any) before they
/// are encrypted and attached. Returns the files to attach, or null if the
/// user cancelled.
Future<List<PickedAttachment>?> confirmAttachments(
  BuildContext context,
  List<PickedAttachment> files,
) => showModalBottomSheet<List<PickedAttachment>>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (_) => CloseOnLock(child: _ConfirmSheet(files: files)),
);

class _ConfirmSheet extends StatefulWidget {
  const _ConfirmSheet({required this.files});

  final List<PickedAttachment> files;

  @override
  State<_ConfirmSheet> createState() => _ConfirmSheetState();
}

class _ConfirmSheetState extends State<_ConfirmSheet> {
  late final _files = List.of(widget.files);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final n = _files.length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Attach ${n == 1 ? 'this file' : '$n files'}?',
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Check ${n == 1 ? 'it' : 'them'} first: tap to preview. Files '
            'are encrypted and stored only on this device.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: context.colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final f in _files)
                  PickedAttachmentTile(
                    key: ObjectKey(f),
                    file: f,
                    onRemove: () => setState(() => _files.remove(f)),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _files.isEmpty
                ? null
                : () => Navigator.of(context).pop(_files),
            child: Text(n == 1 ? 'Attach file' : 'Attach $n files'),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
  }
}
