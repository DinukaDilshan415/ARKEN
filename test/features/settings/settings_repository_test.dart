import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:arken/core/database/meta_database.dart';
import 'package:arken/features/settings/data/settings_repository.dart';
import 'package:arken/features/settings/domain/app_settings.dart';

void main() {
  late MetaDatabase db;
  late SettingsRepository repo;

  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);
  setUp(() {
    db = MetaDatabase(NativeDatabase.memory());
    repo = SettingsRepository(db);
  });
  tearDown(() => db.close());

  test('defaults: 5 minutes, lock on background', () async {
    final s = await repo.load();
    expect(s, AppSettings.defaults);
    expect(s.autoLockDelay, AutoLockDelay.fiveMinutes);
    expect(s.lockOnBackground, isTrue);
  });

  test('save and load round-trip', () async {
    const s = AppSettings(
      autoLockDelay: AutoLockDelay.never,
      lockOnBackground: false,
    );
    await repo.save(s);
    expect(await SettingsRepository(db).load(), s);
    await repo.save(s.copyWith(autoLockDelay: AutoLockDelay.oneMinute));
    expect((await repo.load()).autoLockDelay, AutoLockDelay.oneMinute);
  });

  test('unknown stored values fall back to defaults', () async {
    await db.customStatement(
      "INSERT INTO settings VALUES ('auto_lock_delay', 'forever')",
    );
    expect((await repo.load()).autoLockDelay, AutoLockDelay.fiveMinutes);
  });

  test('delays', () {
    expect(AutoLockDelay.oneMinute.duration, const Duration(minutes: 1));
    expect(AutoLockDelay.never.duration, isNull);
    expect(AppSettings.clipboardClearAfter, const Duration(seconds: 30));
  });

  test('schema-1 meta database gains the settings table', () async {
    await db.customStatement(
      'INSERT INTO vault_meta (id, format_version, vault_id, kdf_salt, '
      'kdf_params, wrapped_key_master, wrapped_key_recovery, '
      'biometrics_enabled, created_at) VALUES '
      "(1, 1, 'v', x'00', '{}', x'00', x'00', 0, '2026-01-01')",
    );
    await db.customStatement('DROP TABLE settings');
    await db.customStatement('PRAGMA user_version = 1');
    // Run the 1 → 2 upgrade step on the version-1 schema.
    await db.migration.onUpgrade(db.createMigrator(), 1, 2);
    expect(await repo.load(), AppSettings.defaults);
    final rows = await db.customSelect('SELECT * FROM vault_meta').get();
    expect(rows, hasLength(1));
  });
}
