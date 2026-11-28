import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:arken/core/theme/arken_status_colors.dart';
import 'package:arken/core/theme/theme_mode_controller.dart';

/// System / Light / Dark switch for the Settings "Appearance" section.
class AppearanceSelector extends ConsumerWidget {
  const AppearanceSelector({super.key});

  static const _options = [
    (ThemeMode.system, Icons.brightness_auto_outlined, 'System'),
    (ThemeMode.light, Icons.light_mode_outlined, 'Light'),
    (ThemeMode.dark, Icons.dark_mode_outlined, 'Dark'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(themeModeProvider);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Theme',
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          Text(
            mode == ThemeMode.system
                ? 'Follows your device setting'
                : 'Always ${mode.name}',
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: context.colors.onSurfaceVariant),
          ),
          const SizedBox(height: 14),
          SegmentedButton<ThemeMode>(
            showSelectedIcon: false,
            segments: [
              for (final (value, icon, label) in _options)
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
