import 'package:drift/drift.dart';

/// Single-row table (id = 1) holding everything needed to unlock the vault.
/// See `VaultMeta` for field meanings. Nothing here is plaintext-secret.
@DataClassName('VaultMetaRow')
class VaultMetaTable extends Table {
  @override
  String get tableName => 'vault_meta';

  IntColumn get id => integer()();
  IntColumn get formatVersion => integer()();
  TextColumn get vaultId => text()();
  BlobColumn get kdfSalt => blob()();

  /// JSON from `KdfParams.toJson()`.
  TextColumn get kdfParams => text()();

  /// `WrappedKey.toBytes()` of the vault key under the master key.
  BlobColumn get wrappedKeyMaster => blob()();

  /// `WrappedKey.toBytes()` of the vault key under the recovery key.
  BlobColumn get wrappedKeyRecovery => blob()();

  BoolColumn get biometricsEnabled =>
      boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<String> get customConstraints => ['CHECK (id = 1)'];
}
