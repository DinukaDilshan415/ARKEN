import 'package:material_ui/material_ui.dart';

/// The two ARKEN looks. Each has a light and a dark variant.
enum ArkenPalette {
  midnightBlue('Midnight Blue', 'Electric blue · Inter · 14 px corners'),
  emeraldVault('Emerald Vault', 'Teal and gold · Plus Jakarta Sans · pills');

  const ArkenPalette(this.label, this.description);

  final String label;
  final String description;
}

/// Raw palette values. Screens never read these: [ArkenTheme.build] turns
/// them into a `ColorScheme` (see the role mapping there).
class PaletteColors {
  final Color background, surface, border, text, muted, primary, link, accent;
  const PaletteColors({
    required this.background,
    required this.surface,
    required this.border,
    required this.text,
    required this.muted,
    required this.primary,
    required this.link,
    required this.accent,
  });
}

class ArkenPalettes {
  static PaletteColors of(ArkenPalette p, Brightness b) {
    final dark = b == Brightness.dark;
    switch (p) {
      case ArkenPalette.midnightBlue:
        return dark
            ? const PaletteColors(
                background: Color(0xFF0B0F14),
                surface: Color(0xFF111827),
                border: Color(0xFF263042),
                text: Color(0xFFF8FAFC),
                muted: Color(0xFF94A3B8),
                primary: Color(0xFF2563EB),
                link: Color(0xFF60A5FA),
                accent: Color(0xFF60A5FA),
              )
            : const PaletteColors(
                background: Color(0xFFF8FAFC),
                surface: Colors.white,
                border: Color(0xFFE2E8F0),
                text: Color(0xFF111827),
                muted: Color(0xFF475569),
                primary: Color(0xFF2563EB),
                link: Color(0xFF1D4ED8),
                accent: Color(0xFF2563EB),
              );
      case ArkenPalette.emeraldVault:
        return dark
            ? const PaletteColors(
                background: Color(0xFF0B1512),
                surface: Color(0xFF13221D),
                border: Color(0xFF22362F),
                text: Color(0xFFF6F4EE),
                muted: Color(0xFFA3B3AD),
                primary: Color(0xFF0F766E),
                link: Color(0xFF5EEAD4),
                accent: Color(0xFFD4A24C),
              )
            : const PaletteColors(
                background: Color(0xFFF6F4EE),
                surface: Colors.white,
                border: Color(0xFFE7E3D8),
                text: Color(0xFF0F1F1A),
                muted: Color(0xFF5B6B66),
                primary: Color(0xFF0F766E),
                link: Color(0xFF0F766E),
                accent: Color(0xFFD4A24C),
              );
    }
  }
}
