import 'package:material_ui/material_ui.dart';

import 'package:arken/core/theme/arken_theme.dart';
import 'package:arken/core/theme/arken_status_colors.dart';

/// Card showing the recovery key as a grid of 4-character groups, plus
/// Save PDF / Print actions.
class RecoveryKeyCard extends StatelessWidget {
  const RecoveryKeyCard({
    super.key,
    required this.displayKey,
    required this.onSavePdf,
    required this.onPrint,
  });

  /// Dash-separated key, e.g. `7KQ4-M2XP-...`.
  final String displayKey;
  final VoidCallback onSavePdf;
  final VoidCallback onPrint;

  static const _columns = 3;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final groups = displayKey.split('-');
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: context.colors.surfaceContainer,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.colors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                Icons.key_rounded,
                color: context.colors.secondary,
                size: 22,
              ),
              const SizedBox(width: 12),
              Text(
                'RECOVERY KEY',
                style: theme.textTheme.titleSmall?.copyWith(
                  color: context.colors.secondary,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 2,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Semantics(
            label: 'Recovery key: ${groups.join(' ')}',
            excludeSemantics: true,
            // Rows of Expanded cells rather than LayoutBuilder: this card
            // lives inside IntrinsicHeight, which LayoutBuilder can't support.
            child: Column(
              children: [
                for (var row = 0; row < groups.length; row += _columns) ...[
                  if (row > 0) const SizedBox(height: 8),
                  Row(
                    children: [
                      for (var col = 0; col < _columns; col++) ...[
                        if (col > 0) const SizedBox(width: 8),
                        Expanded(
                          child: row + col < groups.length
                              ? _KeyGroup(text: groups[row + col])
                              : const SizedBox.shrink(),
                        ),
                      ],
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _CardAction(
                  icon: Icons.download_rounded,
                  label: 'Save PDF',
                  onPressed: onSavePdf,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _CardAction(
                  icon: Icons.print_outlined,
                  label: 'Print',
                  onPressed: onPrint,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _KeyGroup extends StatelessWidget {
  const _KeyGroup({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 40,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: context.colors.surface,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        text,
        style: ArkenTheme.mono.copyWith(
          color: context.colors.onSurface,
          fontSize: 17,
        ),
      ),
    );
  }
}

class _CardAction extends StatelessWidget {
  const _CardAction({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        backgroundColor: context.colors.surface,
        minimumSize: const Size.fromHeight(44),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      icon: Icon(icon, size: 20),
      label: Text(label),
    );
  }
}
