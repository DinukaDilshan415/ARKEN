import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:arken/core/theme/arken_palettes.dart';
import 'package:arken/core/theme/arken_status_colors.dart';
import 'package:arken/core/theme/arken_theme.dart';
import 'package:arken/core/theme/palette_controller.dart';
import 'package:arken/core/theme/theme_mode_controller.dart';

/// Settings "Appearance": two palette preview cards, then the
/// Light / Dark / System switch.
class ThemePicker extends ConsumerWidget {
  const ThemePicker({super.key});

  static const _modes = [
    (ThemeMode.light, Icons.light_mode_outlined, 'Light'),
    (ThemeMode.dark, Icons.dark_mode_outlined, 'Dark'),
    (ThemeMode.system, Icons.brightness_auto_outlined, 'System'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final palette = ref.watch(paletteProvider);
    final mode = ref.watch(themeModeProvider);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: context.colors.onSurfaceVariant,
    );
    final heading = theme.textTheme.titleMedium?.copyWith(
      fontWeight: FontWeight.w600,
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Theme', style: heading),
          const SizedBox(height: 12),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final p in ArkenPalette.values) ...[
                  if (p.index > 0) const SizedBox(width: 12),
                  Expanded(
                    child: PalettePreviewCard(
                      palette: p,
                      selected: p == palette,
                      onTap: () => ref.read(paletteProvider.notifier).select(p),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text('Mode', style: heading),
          const SizedBox(height: 4),
          Text(
            mode == ThemeMode.system
                ? 'Follows your device setting'
                : 'Always ${mode.name}',
            style: muted,
          ),
          const SizedBox(height: 12),
          SegmentedButton<ThemeMode>(
            showSelectedIcon: false,
            segments: [
              for (final (value, icon, label) in _modes)
                ButtonSegment(
                  value: value,
                  icon: Icon(icon),
                  label: Text(label),
                ),
            ],
            selected: {mode},
            onSelectionChanged: (s) =>
                ref.read(themeModeProvider.notifier).setMode(s.single),
          ),
        ],
      ),
    );
  }
}

/// A selectable card with a miniature of [palette] in the current
/// brightness: page, card, primary button and accent.
class PalettePreviewCard extends StatelessWidget {
  const PalettePreviewCard({
    super.key,
    required this.palette,
    required this.selected,
    required this.onTap,
  });

  final ArkenPalette palette;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = context.colors;
    return Semantics(
      button: true,
      selected: selected,
      label: '${palette.label} theme',
      excludeSemantics: true,
      child: Material(
        color: c.surfaceContainer,
        shape: RoundedRectangleBorder(
          borderRadius: context.shapes.card,
          side: BorderSide(
            color: selected ? c.primary : c.outlineVariant,
            width: selected ? 2 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Miniature(palette: palette, brightness: theme.brightness),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        palette.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Icon(
                      selected
                          ? Icons.check_circle_rounded
                          : Icons.circle_outlined,
                      size: 20,
                      color: selected ? c.primary : c.outline,
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  palette.description,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: c.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A tiny screen drawn in [palette]'s own colours and corner style.
class _Miniature extends StatelessWidget {
  const _Miniature({required this.palette, required this.brightness});

  final ArkenPalette palette;
  final Brightness brightness;

  @override
  Widget build(BuildContext context) {
    final s = ArkenTheme.schemeFor(palette, brightness);
    final brand = ArkenTheme.brandFor(palette, brightness);
    final shapes = ArkenTheme.shapesFor(palette);
    final pill = BorderRadius.circular(shapes.pill ? 99 : 4);

    Widget bar(Color color, double widthFactor, [double height = 6]) =>
        FractionallySizedBox(
          alignment: Alignment.centerLeft,
          widthFactor: widthFactor,
          child: Container(
            height: height,
            decoration: BoxDecoration(color: color, borderRadius: pill),
          ),
        );

    return Container(
      height: 104,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: s.surface,
        borderRadius: BorderRadius.circular(shapes.smallRadius),
        border: Border.all(color: s.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Hero panel with the accent.
          Container(
            height: 26,
            padding: const EdgeInsets.symmetric(horizontal: 7),
            decoration: BoxDecoration(
              color: brand.hero,
              borderRadius: BorderRadius.circular(shapes.smallRadius * 0.6),
            ),
            child: Row(
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: brand.heroAccent,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(child: bar(brand.onHero, 0.6, 5)),
                Container(
                  width: 18,
                  height: 10,
                  decoration: BoxDecoration(
                    color: s.tertiary,
                    borderRadius: pill,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          // A card with a title and a muted line.
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 7),
              decoration: BoxDecoration(
                color: s.surfaceContainer,
                borderRadius: BorderRadius.circular(shapes.smallRadius * 0.6),
                border: Border.all(color: s.outlineVariant),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  bar(s.onSurface, 0.7, 5),
                  const SizedBox(height: 4),
                  bar(s.onSurfaceVariant, 0.45, 4),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          Container(
            height: 14,
            decoration: BoxDecoration(color: s.primary, borderRadius: pill),
          ),
        ],
      ),
    );
  }
}
