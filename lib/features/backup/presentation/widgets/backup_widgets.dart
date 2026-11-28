import 'package:material_ui/material_ui.dart';
import 'package:arken/core/theme/arken_status_colors.dart';

/// Rounded dark card used throughout the backup screens.
class BackupCard extends StatelessWidget {
  const BackupCard({
    super.key,
    required this.child,
    this.highlighted = false,
    this.color,
    this.borderColor,
    this.padding = const EdgeInsets.all(18),
  });

  final Widget child;
  final bool highlighted;

  /// Defaults to `colorScheme.surfaceContainer`.
  final Color? color;
  final Color? borderColor;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: color ?? context.colors.surfaceContainer,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(
        color:
            borderColor ??
            (highlighted
                ? context.colors.primary
                : context.colors.outlineVariant),
        width: highlighted ? 1.5 : 1,
      ),
    ),
    child: child,
  );
}

/// Big number with a label underneath ("128 / items").
class StatTile extends StatelessWidget {
  const StatTile({super.key, required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
      decoration: BoxDecoration(
        color: context.colors.surface,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              maxLines: 1,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Text(
            label,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: context.colors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// Small rounded label, e.g. "12 days ago".
class StatusBadge extends StatelessWidget {
  const StatusBadge({
    super.key,
    required this.text,
    this.color,
    this.background,
  });

  final String text;

  /// Default: warning colours (`context.status`).
  final Color? color;
  final Color? background;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    decoration: BoxDecoration(
      color: background ?? context.status.warningContainer,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Text(
      text,
      style: Theme.of(context).textTheme.labelLarge
          ?.copyWith(color: color, fontWeight: FontWeight.w600),
    ),
  );
}

/// Selectable card with a radio, a title, an optional description and
/// extra content shown only while selected. Must sit inside a
/// [RadioGroup] of [T].
class OptionCard<T> extends StatelessWidget {
  const OptionCard({
    super.key,
    required this.value,
    required this.selected,
    required this.title,
    required this.onSelected,
    this.description,
    this.child,
  });

  final T value;
  final bool selected;
  final String title;
  final String? description;
  final ValueChanged<T> onSelected;

  /// Shown below the title when selected (e.g. password fields).
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: context.colors.surfaceContainer,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: selected
              ? context.colors.primary
              : context.colors.outlineVariant,
          width: selected ? 1.5 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => onSelected(value),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 10, 18, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Radio<T>(value: value),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 9),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (description != null) ...[
                            const SizedBox(height: 4),
                            Text(
                              description!,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: context.colors.onSurfaceVariant,
                                height: 1.4,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              if (selected && child != null)
                Padding(
                  padding: const EdgeInsets.only(left: 8, top: 12),
                  child: child,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Section heading such as "Protect this backup with".
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 28, bottom: 14),
    child: Semantics(
      header: true,
      child: Text(
        text,
        style: Theme.of(context).textTheme.titleLarge
            ?.copyWith(fontWeight: FontWeight.w700),
      ),
    ),
  );
}

/// Obscured password input without a label (used inside option cards).
class SecretInput extends StatelessWidget {
  const SecretInput({
    super.key,
    required this.controller,
    required this.hint,
    this.errorText,
    this.onChanged,
    this.onSubmitted,
    this.enabled = true,
  });

  final TextEditingController controller;
  final String hint;
  final String? errorText;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final bool enabled;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    enabled: enabled,
    obscureText: true,
    obscuringCharacter: '•',
    autocorrect: false,
    enableSuggestions: false,
    enableIMEPersonalizedLearning: false,
    keyboardType: TextInputType.visiblePassword,
    onChanged: onChanged,
    onSubmitted: onSubmitted,
    style: Theme.of(context).textTheme.titleMedium
        ?.copyWith(letterSpacing: 1.5),
    decoration: InputDecoration(
      hintText: hint,
      errorText: errorText,
      fillColor: context.colors.surface,
    ),
  );
}
