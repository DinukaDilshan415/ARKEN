import 'dart:convert';

import 'package:drift/drift.dart';

import 'package:arken/core/crypto/crypto.dart';
import 'package:arken/core/database/meta_database.dart';
import 'package:arken/features/auth/domain/vault_meta.dart';
import 'package:arken/features/auth/domain/vault_meta_repository.dart';

class DriftVaultMetaRepository implements VaultMetaRepository {
  DriftVaultMetaRepository(this._db);

  final MetaDatabase _db;

  static const _rowId = 1;

  @override
  Future<VaultMeta?> load() async {
    final row = await (_db.select(
      _db.vaultMetaTable,
    )..where((t) => t.id.equals(_rowId))).getSingleOrNull();
    if (row == null) return null;
    if (row.formatVersion != VaultMeta.formatVersion) {
      throw const CryptoFormatException('Unsupported vault_meta version');
    }
    return VaultMeta(
      vaultId: row.vaultId,
      kdfSalt: row.kdfSalt,
      kdfParams: KdfParams.fromJson(
        jsonDecode(row.kdfParams) as Map<String, Object?>,
      ),
      wrappedByMaster: WrappedKey.fromBytes(row.wrappedKeyMaster),
      wrappedByRecovery: WrappedKey.fromBytes(row.wrappedKeyRecovery),
      createdAt: row.createdAt,
      biometricsEnabled: row.biometricsEnabled,
    );
  }

  @override
  Future<void> create(VaultMeta meta) async {
    try {
      await _db
          .into(_db.vaultMetaTable)
          .insert(
            VaultMetaTableCompanion.insert(
              id: const Value(_rowId),
              formatVersion: VaultMeta.formatVersion,
              vaultId: meta.vaultId,
              kdfSalt: meta.kdfSalt,
              kdfParams: jsonEncode(meta.kdfParams.toJson()),
              wrappedKeyMaster: meta.wrappedByMaster.toBytes(),
              wrappedKeyRecovery: meta.wrappedByRecovery.toBytes(),
              biometricsEnabled: Value(meta.biometricsEnabled),
              createdAt: meta.createdAt,
            ),
            mode: InsertMode.insert,
          );
    } on Exception {
      // Primary-key conflict: never overwrite an existing vault.
      if (await load() != null) throw StateError('Vault already exists');
      rethrow;
    }
  }

  @override
  Future<void> setBiometricsEnabled({required bool enabled}) async {
    await (_db.update(_db.vaultMetaTable)..where((t) => t.id.equals(_rowId)))
        .write(VaultMetaTableCompanion(biometricsEnabled: Value(enabled)));
  }

  @override
  Future<void> updateMasterKey({
    required Uint8List kdfSalt,
    required KdfParams kdfParams,
    required WrappedKey wrappedByMaster,
  }) async {
    final count =
        await (_db.update(
          _db.vaultMetaTable,
        )..where((t) => t.id.equals(_rowId))).write(
          VaultMetaTableCompanion(
            kdfSalt: Value(kdfSalt),
            kdfParams: Value(jsonEncode(kdfParams.toJson())),
            wrappedKeyMaster: Value(wrappedByMaster.toBytes()),
          ),
        );
    if (count != 1) throw StateError('No vault');
  }

  @override
  Future<void> updateRecoveryKey(WrappedKey wrappedByRecovery) async {
    final count =
        await (_db.update(
          _db.vaultMetaTable,
        )..where((t) => t.id.equals(_rowId))).write(
          VaultMetaTableCompanion(
            wrappedKeyRecovery: Value(wrappedByRecovery.toBytes()),
          ),
        );
    if (count != 1) throw StateError('No vault');
  }

  @override
  Future<void> delete() async {
    await (_db.delete(
      _db.vaultMetaTable,
    )..where((t) => t.id.equals(_rowId))).go();
  }
}
