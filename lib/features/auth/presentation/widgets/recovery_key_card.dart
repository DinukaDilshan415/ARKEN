import 'package:material_ui/material_ui.dart';

import 'package:arken/core/theme/arken_theme.dart';
import 'package:arken/core/widgets/arken_logo.dart';
import 'package:arken/core/theme/arken_status_colors.dart';

/// Card showing the recovery key as a grid of 4-character groups, plus
/// Save PDF / Print actions.
class RecoveryKeyCard extends StatelessWidget {
  const RecoveryKeyCard({
    super.key,
    required this.displayKey,
    required this.onSavePdf,
    required this.onPrint,
    this.createdLabel = '',
  });

  /// "Created 29 Nov 2026 · keep private".
  final String createdLabel;

  /// Dash-separated key, e.g. `7KQ4-M2XP-...`.
  final String displayKey;
  final VoidCallback onSavePdf;
  final VoidCallback onPrint;

  static const _columns = 3;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final groups = displayKey.split('-');
    final card = Container(
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 20),
      decoration: BoxDecoration(
        // Dark hero card in every palette, like a printed key card.
        color: context.brand.hero,
        borderRadius: BorderRadius.circular(context.shapes.cardRadius + 6),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const ArkenLogo(size: 22, onHero: true),
              const SizedBox(width: 12),
              // Both labels shrink on narrow cards instead of overflowing.
              Flexible(
                child: Text(
                  'ARKEN',
                  maxLines: 1,
                  overflow: TextOverflow.fade,
                  softWrap: false,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: context.brand.onHero,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 4,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'RECOVERY KEY',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: context.brand.heroHighlight,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 2,
                  ),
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
          const SizedBox(height: 18),
          Text(
            createdLabel,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: context.brand.heroMuted,
            ),
          ),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        card,
        const SizedBox(height: 16),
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
        color: context.brand.heroTile,
        borderRadius: context.shapes.small,
      ),
      child: Text(
        text,
        style: ArkenTheme.mono.copyWith(
          color: context.brand.onHero,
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
      style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
      icon: Icon(icon, size: 22, color: context.colors.secondary),
      label: Text(label),
    );
  }
}
