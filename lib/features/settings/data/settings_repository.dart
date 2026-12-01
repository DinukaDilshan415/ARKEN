import 'package:arken/core/database/meta_database.dart';
import 'package:arken/features/settings/domain/app_settings.dart';

/// Reads and writes [AppSettings] in the metadata database, so they are
/// available before unlock (e.g. to configure auto-lock immediately).
class SettingsRepository {
  SettingsRepository(this._db);

  final MetaDatabase _db;

  static const _autoLockKey = 'auto_lock_delay';
  static const _lockOnBackgroundKey = 'lock_on_background';
  static const _lastBackupKey = 'last_backup_at';
  static const _hiddenCategoriesKey = 'hidden_categories';

  Future<AppSettings> load() async {
    final rows = await _db.select(_db.settingsTable).get();
    final map = {for (final r in rows) r.key: r.value};
    return AppSettings(
      autoLockDelay: AutoLockDelay.parse(map[_autoLockKey]),
      lockOnBackground: map[_lockOnBackgroundKey] != 'false', // default true
      lastBackupAt: DateTime.tryParse(map[_lastBackupKey] ?? ''),
      hiddenCategories: {
        for (final id in (map[_hiddenCategoriesKey] ?? '').split(','))
          if (id.isNotEmpty) id,
      },
    );
  }

  Future<void> save(AppSettings settings) => _db.batch((b) {
    b.insertAllOnConflictUpdate(_db.settingsTable, [
      SettingsTableCompanion.insert(
        key: _autoLockKey,
        value: settings.autoLockDelay.name,
      ),
      SettingsTableCompanion.insert(
        key: _lockOnBackgroundKey,
        value: '${settings.lockOnBackground}',
      ),
      if (settings.lastBackupAt case final at?)
        SettingsTableCompanion.insert(
          key: _lastBackupKey,
          value: at.toUtc().toIso8601String(),
        ),
      // Ids are built-in names or hex template ids: never contain commas.
      SettingsTableCompanion.insert(
        key: _hiddenCategoriesKey,
        value: (settings.hiddenCategories.toList()..sort()).join(','),
      ),
    ]);
  });
}
