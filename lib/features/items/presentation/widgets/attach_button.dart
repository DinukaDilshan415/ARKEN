import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:arken/core/theme/arken_status_colors.dart';

/// Dashed "Attach file, photo or scan" target.
class AttachButton extends StatelessWidget {
  const AttachButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  static const _height = 64.0;

  @override
  Widget build(BuildContext context) {
    // Shaped like a control: a pill with pill shapes, else rounded.
    final radius = math.min(context.shapes.controlRadius, _height / 2);
    return CustomPaint(
      painter: _DashedBorderPainter(
        context.colors.onSurfaceVariant.withValues(alpha: 0.5),
        radius,
      ),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(radius),
        child: SizedBox(
          height: _height,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.attach_file_rounded, color: context.colors.secondary),
              const SizedBox(width: 12),
              Flexible(
                child: Text(
                  'Attach file, photo or scan',
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DashedBorderPainter extends CustomPainter {
  const _DashedBorderPainter(this.color, this.radius);

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)),
      );
    for (final metric in path.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 10) {
        canvas.drawPath(metric.extractPath(d, d + 5), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorderPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.radius != radius;
}
