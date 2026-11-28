import 'package:material_ui/material_ui.dart';

/// Rounded square with the item's initial on a colour derived from its
/// title, so the same item always looks the same.
class ItemAvatar extends StatelessWidget {
  const ItemAvatar({super.key, required this.title, this.size = 44});

  final String title;
  final double size;

  /// White initials: every palette colour is dark enough in both themes.
  static const _initialColor = Color(0xFFFFFFFF);

  static const _palette = [
    Color(0xFF2563EB), // blue
    Color(0xFF4F46E5), // indigo
    Color(0xFF0E7490), // teal
    Color(0xFF334155), // slate
    Color(0xFF9F1239), // rose
    Color(0xFFC2410C), // orange
    Color(0xFF6D28D9), // violet
    Color(0xFF047857), // emerald
  ];

  static Color colorFor(String title) {
    var hash = 0;
    for (final unit in title.toLowerCase().codeUnits) {
      hash = (hash * 31 + unit) & 0x7fffffff;
    }
    return _palette[hash % _palette.length];
  }

  @override
  Widget build(BuildContext context) {
    final trimmed = title.trim();
    final initial = trimmed.isEmpty
        ? '?'
        : String.fromCharCode(trimmed.runes.first).toUpperCase();
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: colorFor(trimmed),
          borderRadius: BorderRadius.circular(size * 0.27),
        ),
        child: Text(
          initial,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            color: _initialColor,
            fontWeight: FontWeight.w700,
            fontSize: size * 0.42,
          ),
        ),
      ),
    );
  }
}
