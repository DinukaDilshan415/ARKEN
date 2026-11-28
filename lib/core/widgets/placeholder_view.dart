import 'package:material_ui/material_ui.dart';

/// Temporary scaffold used by screens that are not built yet.
class PlaceholderView extends StatelessWidget {
  const PlaceholderView({
    super.key,
    required this.title,
    this.subtitle,
    this.actions = const [],
  });

  final String title;
  final String? subtitle;

  /// Optional navigation shortcuts shown as buttons (label -> callback).
  final List<(String, VoidCallback)> actions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(title, style: theme.textTheme.headlineMedium),
              if (subtitle != null) ...[
                const SizedBox(height: 8),
                Text(
                  subtitle!,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
              const SizedBox(height: 24),
              for (final (label, onPressed) in actions)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: TextButton(onPressed: onPressed, child: Text(label)),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
