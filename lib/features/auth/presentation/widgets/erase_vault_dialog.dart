import 'package:material_ui/material_ui.dart';

import 'package:arken/core/theme/arken_status_colors.dart';

/// Asks the user to type ERASE before the vault is deleted for good.
/// Returns true only if they did.
Future<bool> confirmEraseVault(BuildContext context) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => const _EraseDialog(),
  );
  return ok ?? false;
}

class _EraseDialog extends StatefulWidget {
  const _EraseDialog();

  @override
  State<_EraseDialog> createState() => _EraseDialogState();
}

class _EraseDialogState extends State<_EraseDialog> {
  static const _word = 'ERASE';
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final matches = _text.text.trim().toUpperCase() == _word;
    return AlertDialog(
      icon: Icon(Icons.warning_amber_rounded, color: context.colors.error),
      title: const Text('Erase this vault?'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Every item, file and setting in this vault is deleted from '
              'this device for good. ARKEN has no copy and cannot bring it '
              'back.\n\n'
              'If you have a .arken backup and its password, you can '
              'restore it into the new vault afterwards.',
            ),
            const SizedBox(height: 18),
            Text('Type $_word to confirm', style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            TextField(
              controller: _text,
              autocorrect: false,
              enableSuggestions: false,
              textCapitalization: TextCapitalization.characters,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(hintText: _word),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        TextButton(
          style: TextButton.styleFrom(foregroundColor: context.colors.error),
          onPressed: matches ? () => Navigator.pop(context, true) : null,
          child: const Text('Erase vault'),
        ),
      ],
    );
  }
}
