import 'package:material_ui/material_ui.dart';

import 'package:arken/features/settings/domain/app_settings.dart';
import 'package:arken/core/theme/arken_status_colors.dart';

/// Bottom sheet to pick the inactivity delay. Returns null if dismissed.
Future<AutoLockDelay?> showAutoLockSheet(
  BuildContext context, {
  required AutoLockDelay current,
}) {
  return showModalBottomSheet<AutoLockDelay>(
    context: context,
    backgroundColor: context.colors.surfaceContainer,
    showDragHandle: true,
    // Taller than the default 9/16 cap when needed; scrolls beyond that.
    isScrollControlled: true,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(context.shapes.cardRadius),
      ),
    ),
    builder: (context) {
      final theme = Theme.of(context);
      return SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 4),
                child: Text(
                  'Auto-lock',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
                child: Text(
                  'Lock the vault after this long without any taps or key '
                  'presses.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: context.colors.onSurfaceVariant,
                  ),
                ),
              ),
              RadioGroup<AutoLockDelay>(
                groupValue: current,
                onChanged: (d) => Navigator.pop(context, d),
                child: Column(
                  children: [
                    for (final d in AutoLockDelay.values)
                      RadioListTile<AutoLockDelay>(
                        value: d,
                        title: Text(d.label),
                        subtitle: d == AutoLockDelay.never
                            ? const Text('Not recommended')
                            : null,
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      );
    },
  );
}
