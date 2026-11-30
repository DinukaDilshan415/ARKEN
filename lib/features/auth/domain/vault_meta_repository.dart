import 'dart:typed_data';

import 'package:arken/core/crypto/crypto.dart';

import 'vault_meta.dart';

/// Persistence for the single [VaultMeta] record.
abstract interface class VaultMetaRepository {
  /// The stored record, or null if no vault has been created yet.
  Future<VaultMeta?> load();

  /// Stores the record for a new vault. Throws [StateError] if one exists.
  Future<void> create(VaultMeta meta);

  Future<void> setBiometricsEnabled({required bool enabled});

  /// Replaces the master-password wrapping (new password: new salt and
  /// wrapped vault key). The vault key itself is unchanged.
  Future<void> updateMasterKey({
    required Uint8List kdfSalt,
    required KdfParams kdfParams,
    required WrappedKey wrappedByMaster,
  });

  /// Replaces the recovery-key wrapping (a new Recovery Kit). The previous
  /// recovery key stops working.
  Future<void> updateRecoveryKey(WrappedKey wrappedByRecovery);

  /// Deletes the vault record (erasing the vault).
  Future<void> delete();
}
