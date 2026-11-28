import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:arken/core/database/database_provider.dart';
import 'package:arken/features/settings/data/settings_repository.dart';
import 'package:arken/features/settings/domain/app_settings.dart';

/// Settings loaded at startup (overridden in `main()`), so auto-lock is
/// configured before the first frame.
final initialSettingsProvider = Provider<AppSettings>(
  (ref) => AppSettings.defaults,
);

final settingsRepositoryProvider = Provider<SettingsRepository>(
  (ref) => SettingsRepository(ref.watch(metaDatabaseProvider)),
);

final settingsControllerProvider =
    NotifierProvider<SettingsController, AppSettings>(SettingsController.new);

class SettingsController extends Notifier<AppSettings> {
  @override
  AppSettings build() => ref.read(initialSettingsProvider);

  Future<void> setAutoLockDelay(AutoLockDelay delay) =>
      _save(state.copyWith(autoLockDelay: delay));

  Future<void> setLockOnBackground({required bool enabled}) =>
      _save(state.copyWith(lockOnBackground: enabled));

  Future<void> recordBackup(DateTime at) =>
      _save(state.copyWith(lastBackupAt: at));

  Future<void> _save(AppSettings next) async {
    final previous = state;
    state = next;
    try {
      await ref.read(settingsRepositoryProvider).save(next);
    } catch (_) {
      state = previous;
      rethrow;
    }
  }
}
