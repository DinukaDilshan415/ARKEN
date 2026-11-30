import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'arken_palettes.dart';
import 'theme_mode_controller.dart';

final paletteProvider = NotifierProvider<PaletteNotifier, ArkenPalette>(
  PaletteNotifier.new,
);

/// The chosen [ArkenPalette], saved in shared_preferences.
/// Defaults to Emerald Vault.
class PaletteNotifier extends Notifier<ArkenPalette> {
  static const prefsKey = 'theme_palette';
  static const defaultPalette = ArkenPalette.emeraldVault;

  @override
  ArkenPalette build() {
    final saved = ref.read(sharedPreferencesProvider).getString(prefsKey);
    return ArkenPalette.values.where((p) => p.name == saved).firstOrNull ??
        defaultPalette;
  }

  Future<void> select(ArkenPalette palette) async {
    if (palette == state) return;
    state = palette;
    await ref.read(sharedPreferencesProvider).setString(prefsKey, palette.name);
  }
}
