import 'package:material_ui/material_ui.dart';

import 'package:arken/core/theme/arken_status_colors.dart';

/// The dark hero card at the top of the dashboard: protected item count,
/// health badge, and weak-password / last-backup tiles.
class VaultSummaryCard extends StatelessWidget {
  const VaultSummaryCard({
    super.key,
    required this.totalItems,
    required this.healthScore,
    required this.weakCount,
    required this.lastBackup,
    required this.onWeakTap,
    required this.onBackupTap,
  });

  final int totalItems;
  final int healthScore;
  final int weakCount;

  /// "12 days ago", "Today" or "Never".
  final String lastBackup;
  final VoidCallback onWeakTap;
  final VoidCallback onBackupTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brand = context.brand;
    return Container(
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 22),
      decoration: BoxDecoration(
        color: brand.hero,
        borderRadius: BorderRadius.circular(context.shapes.cardRadius + 6),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Protected items',
            style: theme.textTheme.bodyLarge?.copyWith(color: brand.heroMuted),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '$totalItems',
                    style: theme.textTheme.displayMedium?.copyWith(
                      color: brand.onHero,
                      fontWeight: FontWeight.w800,
                      height: 1.1,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              _HealthBadge(score: healthScore),
            ],
          ),
          const SizedBox(height: 18),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _HeroTile(
                    label: 'Weak passwords',
                    value: weakCount == 0 ? 'None' : '$weakCount to fix',
                    onTap: onWeakTap,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _HeroTile(
                    label: 'Last backup',
                    value: lastBackup,
                    onTap: onBackupTap,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HealthBadge extends StatelessWidget {
  const _HealthBadge({required this.score});
  final int score;

  @override
  Widget build(BuildContext context) {
    final brand = context.brand;
    return Semantics(
      label: 'Vault health $score out of 100',
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: brand.heroTile,
          shape: const StadiumBorder(),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.shield_outlined, size: 18, color: brand.heroAccent),
              const SizedBox(width: 8),
              Text(
                'Health $score',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  color: brand.heroAccent,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeroTile extends StatelessWidget {
  const _HeroTile({
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brand = context.brand;
    return Material(
      color: brand.heroTile,
      borderRadius: context.shapes.card,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: brand.heroMuted,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleLarge?.copyWith(
                  color: brand.heroHighlight,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
