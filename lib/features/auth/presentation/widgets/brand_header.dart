import 'package:material_ui/material_ui.dart';

import 'package:arken/core/theme/arken_status_colors.dart';
import 'package:arken/core/widgets/arken_logo.dart';

/// Dark hero panel for the unlock screen: the logo in a ringed badge, the
/// ARKEN wordmark and the tagline. Rounded at the bottom on phones
/// ([bottomOnly]) and all round on desktop.
class BrandHeader extends StatelessWidget {
  const BrandHeader({super.key, this.bottomOnly = true});

  final bool bottomOnly;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brand = context.brand;
    final radius = Radius.circular(context.shapes.cardRadius * 2);
    return Container(
      decoration: BoxDecoration(
        color: brand.hero,
        borderRadius: bottomOnly
            ? BorderRadius.vertical(bottom: radius)
            : BorderRadius.all(radius),
      ),
      padding: const EdgeInsets.fromLTRB(24, 48, 24, 44),
      child: SafeArea(
        bottom: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const _LogoRing(),
            const SizedBox(height: 28),
            Text(
              'ARKEN',
              textAlign: TextAlign.center,
              style: theme.textTheme.displaySmall?.copyWith(
                color: brand.onHero,
                fontWeight: FontWeight.w800,
                letterSpacing: 14,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'Everything important.',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium?.copyWith(
                color: brand.heroMuted,
                fontWeight: FontWeight.w400,
              ),
            ),
            Text(
              'Protected in one place.',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium?.copyWith(
                color: brand.heroHighlight,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Logo on a raised disc inside a thin accent ring.
class _LogoRing extends StatelessWidget {
  const _LogoRing();

  @override
  Widget build(BuildContext context) {
    final brand = context.brand;
    return Container(
      width: 136,
      height: 136,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: brand.heroHighlight, width: 1.5),
      ),
      child: Container(
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: brand.heroTile,
          shape: BoxShape.circle,
        ),
        child: const ArkenLogo(size: 52, onHero: true),
      ),
    );
  }
}
