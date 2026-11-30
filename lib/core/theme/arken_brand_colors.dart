import 'package:material_ui/material_ui.dart';

/// The dark "hero" panels from the designs (sidebar, bottom bar, recovery
/// card) and the logo colours. `ColorScheme` has no roles for these.
///
/// Hero panels stay dark in both light and dark mode: in light mode they
/// use the palette's ink colour, in dark mode its card colour.
@immutable
class ArkenBrandColors extends ThemeExtension<ArkenBrandColors> {
  const ArkenBrandColors({
    required this.hero,
    required this.onHero,
    required this.heroMuted,
    required this.heroTile,
    required this.heroAccent,
    required this.heroHighlight,
    required this.heroSelected,
    required this.onHeroSelected,
    required this.logo,
    required this.logoOnHero,
    required this.logoKeyhole,
  });

  final Color hero;

  /// Text on [hero].
  final Color onHero;

  /// Secondary text and inactive icons on [hero].
  final Color heroMuted;

  /// Raised tiles inside a hero panel (key groups, buttons).
  final Color heroTile;

  /// Links, selected icons and highlights on [hero].
  final Color heroAccent;

  /// Labels and badges on [hero] in the palette's accent (gold in Emerald).
  final Color heroHighlight;

  /// The selected entry inside a hero panel and its text.
  final Color heroSelected;
  final Color onHeroSelected;

  /// Logo "A" on the page background and on [hero], and its keyhole.
  final Color logo;
  final Color logoOnHero;
  final Color logoKeyhole;

  @override
  ArkenBrandColors copyWith({
    Color? hero,
    Color? onHero,
    Color? heroMuted,
    Color? heroTile,
    Color? heroAccent,
    Color? heroHighlight,
    Color? heroSelected,
    Color? onHeroSelected,
    Color? logo,
    Color? logoOnHero,
    Color? logoKeyhole,
  }) => ArkenBrandColors(
    hero: hero ?? this.hero,
    onHero: onHero ?? this.onHero,
    heroMuted: heroMuted ?? this.heroMuted,
    heroTile: heroTile ?? this.heroTile,
    heroAccent: heroAccent ?? this.heroAccent,
    heroHighlight: heroHighlight ?? this.heroHighlight,
    heroSelected: heroSelected ?? this.heroSelected,
    onHeroSelected: onHeroSelected ?? this.onHeroSelected,
    logo: logo ?? this.logo,
    logoOnHero: logoOnHero ?? this.logoOnHero,
    logoKeyhole: logoKeyhole ?? this.logoKeyhole,
  );

  @override
  ArkenBrandColors lerp(ArkenBrandColors? other, double t) {
    if (other == null) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return ArkenBrandColors(
      hero: mix(hero, other.hero),
      onHero: mix(onHero, other.onHero),
      heroMuted: mix(heroMuted, other.heroMuted),
      heroTile: mix(heroTile, other.heroTile),
      heroAccent: mix(heroAccent, other.heroAccent),
      heroHighlight: mix(heroHighlight, other.heroHighlight),
      heroSelected: mix(heroSelected, other.heroSelected),
      onHeroSelected: mix(onHeroSelected, other.onHeroSelected),
      logo: mix(logo, other.logo),
      logoOnHero: mix(logoOnHero, other.logoOnHero),
      logoKeyhole: mix(logoKeyhole, other.logoKeyhole),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ArkenBrandColors &&
      other.hero == hero &&
      other.onHero == onHero &&
      other.heroMuted == heroMuted &&
      other.heroTile == heroTile &&
      other.heroAccent == heroAccent &&
      other.heroHighlight == heroHighlight &&
      other.heroSelected == heroSelected &&
      other.onHeroSelected == onHeroSelected &&
      other.logo == logo &&
      other.logoOnHero == logoOnHero &&
      other.logoKeyhole == logoKeyhole;

  @override
  int get hashCode => Object.hash(
    hero,
    onHero,
    heroMuted,
    heroTile,
    heroAccent,
    heroHighlight,
    heroSelected,
    onHeroSelected,
    logo,
    logoOnHero,
    logoKeyhole,
  );
}
