import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Plain app preferences (not secret). Overridden in `main()` and tests.
final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('sharedPreferencesProvider not set'),
);

final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeMode>(
  ThemeModeNotifier.new,
);

/// Light / dark / system appearance, saved in shared_preferences.
/// Defaults to dark (ARKEN's signature look).
class ThemeModeNotifier extends Notifier<ThemeMode> {
  static const prefsKey = 'theme_mode';
  static const defaultMode = ThemeMode.dark;

  @override
  ThemeMode build() {
    final saved = ref.read(sharedPreferencesProvider).getString(prefsKey);
    return ThemeMode.values.where((m) => m.name == saved).firstOrNull ??
        defaultMode;
  }

  Future<void> setMode(ThemeMode mode) async {
    if (mode == state) return;
    state = mode;
    await ref.read(sharedPreferencesProvider).setString(prefsKey, mode.name);
  }
}
