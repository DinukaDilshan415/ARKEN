import 'package:drift/drift.dart';

import 'package:arken/features/auth/data/vault_meta_table.dart';
import 'package:arken/features/settings/data/settings_table.dart';

part 'meta_database.g.dart';

/// Pre-unlock database (vault_meta, settings). SQLCipher-encrypted with a
/// device key; open it with `openMetaDatabase()`. Tests can pass an
/// in-memory executor.
@DriftDatabase(tables: [VaultMetaTable, SettingsTable])
class MetaDatabase extends _$MetaDatabase {
  MetaDatabase(super.executor);

  /// 1: vault_meta. 2: settings.
  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => m.createAll(),
    onUpgrade: (m, from, to) async {
      if (from < 2) await m.createTable(settingsTable);
    },
  );
}
