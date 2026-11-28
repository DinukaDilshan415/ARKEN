import 'vault_meta.dart';

/// Persistence for the single [VaultMeta] record.
abstract interface class VaultMetaRepository {
  /// The stored record, or null if no vault has been created yet.
  Future<VaultMeta?> load();

  /// Stores the record for a new vault. Throws [StateError] if one exists.
  Future<void> create(VaultMeta meta);

  Future<void> setBiometricsEnabled({required bool enabled});
}
