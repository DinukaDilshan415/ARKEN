import 'package:material_ui/material_ui.dart';

import 'package:arken/core/theme/arken_status_colors.dart';

/// Soft rounded square with the item's initial. The tint (link or accent)
/// is derived from the title, so the same item always looks the same.
class ItemAvatar extends StatelessWidget {
  const ItemAvatar({super.key, required this.title, this.size = 44});

  final String title;
  final double size;

  /// Stable per title: true → accent tint, false → link tint.
  static bool accentFor(String title) {
    var hash = 0;
    for (final unit in title.toLowerCase().codeUnits) {
      hash = (hash * 31 + unit) & 0x7fffffff;
    }
    return hash.isOdd;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final trimmed = title.trim();
    final initial = trimmed.isEmpty
        ? '?'
        : String.fromCharCode(trimmed.runes.first).toUpperCase();
    final accent = accentFor(trimmed);
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: accent
              ? c.tertiaryContainer
              : Color.alphaBlend(
                  c.secondary.withValues(alpha: 0.13),
                  c.surface,
                ),
          borderRadius: BorderRadius.circular(size * 0.3),
        ),
        child: Text(
          initial,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            color: accent ? c.onTertiaryContainer : c.secondary,
            fontWeight: FontWeight.w800,
            fontSize: size * 0.42,
          ),
        ),
      ),
    );
  }
}
