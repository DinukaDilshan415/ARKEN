import 'package:material_ui/material_ui.dart';

import 'package:arken/core/theme/arken_status_colors.dart';

/// Dark pill track with segments; the selected one is a light pill.
/// Used for list filters ("All · Favourites · Weak · Recent").
class HeroSegmented<T> extends StatelessWidget {
  const HeroSegmented({
    super.key,
    required this.segments,
    required this.selected,
    required this.onSelected,
  });

  final List<(T, String)> segments;
  final T selected;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final brand = context.brand;
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: ShapeDecoration(
        color: brand.hero,
        shape: context.shapes.pill
            ? const StadiumBorder()
            : RoundedRectangleBorder(borderRadius: context.shapes.card),
      ),
      child: Row(
        children: [
          for (final (value, label) in segments)
            Expanded(
              child: Semantics(
                button: true,
                selected: value == selected,
                child: Material(
                  color: value == selected
                      ? brand.heroSelected
                      : Colors.transparent,
                  shape: context.shapes.pill
                      ? const StadiumBorder()
                      : RoundedRectangleBorder(
                          borderRadius: context.shapes.small,
                        ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => onSelected(value),
                    child: SizedBox(
                      height: 44,
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              label,
                              maxLines: 1,
                              style: theme.textTheme.titleSmall?.copyWith(
                                color: value == selected
                                    ? brand.onHeroSelected
                                    : brand.heroMuted,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
