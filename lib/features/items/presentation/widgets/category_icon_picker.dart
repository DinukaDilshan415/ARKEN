import 'package:material_ui/material_ui.dart';

import 'package:arken/core/theme/arken_status_colors.dart';
import 'package:arken/core/widgets/arken_icons.dart';

/// Grid of round icon choices for a custom category.
class CategoryIconPicker extends StatelessWidget {
  const CategoryIconPicker({
    super.key,
    required this.selected,
    required this.onSelected,
    this.enabled = true,
  });

  final String selected;
  final ValueChanged<String> onSelected;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        for (final MapEntry(key: name, value: icon)
            in customCategoryIcons.entries)
          Semantics(
            button: true,
            selected: name == selected,
            label: name,
            excludeSemantics: true,
            child: Material(
              key: ValueKey('icon-$name'),
              color: name == selected ? c.primary : c.surface,
              shape: CircleBorder(
                side: name == selected
                    ? BorderSide.none
                    : BorderSide(color: c.outlineVariant),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: enabled ? () => onSelected(name) : null,
                child: SizedBox.square(
                  dimension: 46,
                  child: Icon(
                    icon,
                    size: 22,
                    color: name == selected ? c.onPrimary : c.secondary,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
