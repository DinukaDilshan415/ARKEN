import 'package:material_ui/material_ui.dart';

import 'package:arken/core/theme/arken_colors.dart';

/// The ARKEN mark: a solid "A" with a keyhole in its opening.
class ArkenLogo extends StatelessWidget {
  const ArkenLogo({super.key, this.size = 84});

  /// Height of the mark; the width is ~1.04x the height.
  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'ARKEN logo',
      image: true,
      child: CustomPaint(
        size: Size(size * 1.04, size),
        painter: const ArkenLogoPainter(),
      ),
    );
  }
}

/// Paints the mark into any [Size] with a ~1.04:1 aspect ratio. Public so the
/// branding script can render app icons and splash images from it.
class ArkenLogoPainter extends CustomPainter {
  const ArkenLogoPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Outer triangle minus an inner notch rising from the base.
    final outer = Path()
      ..moveTo(w * 0.5, 0)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    final notch = Path()
      ..moveTo(w * 0.5, h * 0.42)
      ..lineTo(w * 0.75, h)
      ..lineTo(w * 0.25, h)
      ..close();
    canvas.drawPath(
      Path.combine(PathOperation.difference, outer, notch),
      Paint()..color = ArkenColors.primary,
    );

    // Keyhole: round head and a slightly flared stem.
    final keyhole = Paint()..color = ArkenColors.accentText;
    canvas.drawCircle(Offset(w * 0.5, h * 0.71), w * 0.08, keyhole);
    canvas.drawPath(
      Path()
        ..moveTo(w * 0.47, h * 0.74)
        ..lineTo(w * 0.53, h * 0.74)
        ..lineTo(w * 0.56, h)
        ..lineTo(w * 0.44, h)
        ..close(),
      keyhole,
    );
  }

  @override
  bool shouldRepaint(ArkenLogoPainter oldDelegate) => false;
}
