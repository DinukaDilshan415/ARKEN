import 'package:material_ui/material_ui.dart';
import 'package:arken/core/theme/arken_status_colors.dart';

/// The rounded-square icon button used in headers (back, lock, sort, star)
/// and on field rows (copy, reveal).
class SquareIconButton extends StatelessWidget {
  const SquareIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.size = 48,
    this.color,
    this.background,
    this.bordered = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final double size;
  final Color? color;

  /// Defaults to `colorScheme.surfaceContainer`.
  final Color? background;
  final bool bordered;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      icon: Icon(icon, color: color),
      style: IconButton.styleFrom(
        backgroundColor: background ?? context.colors.surfaceContainer,
        foregroundColor: context.colors.onSurface,
        fixedSize: Size.square(size),
        minimumSize: Size.square(size),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(size * 0.28),
          side: bordered
              ? BorderSide(color: context.colors.outlineVariant)
              : BorderSide.none,
        ),
      ),
    );
  }
}
