import 'dart:typed_data';

import 'package:meta/meta.dart';

import 'package:arken/core/crypto/crypto.dart';

/// Everything needed to unlock the vault, stored in the `vault_meta` table.
///
/// Contains no secrets in the clear: the salt and KDF params are public by
/// design, and the vault key only appears wrapped (encrypted).
@immutable
class VaultMeta {
  const VaultMeta({
    required this.vaultId,
    required this.kdfSalt,
    required this.kdfParams,
    required this.wrappedByMaster,
    required this.wrappedByRecovery,
    required this.createdAt,
    this.biometricsEnabled = false,
  });

  /// Current layout of this record. Bump when fields change meaning.
  static const formatVersion = 1;

  /// Random id; also namespaces the biometric key in secure storage so a
  /// stale entry from an older vault can never be picked up.
  final String vaultId;
  final Uint8List kdfSalt;
  final KdfParams kdfParams;

  /// Vault key wrapped with the Argon2id master key.
  final WrappedKey wrappedByMaster;

  /// Vault key wrapped with the recovery key.
  final WrappedKey wrappedByRecovery;

  final DateTime createdAt;

  /// Whether a biometric-protected copy of the vault key exists.
  final bool biometricsEnabled;

  VaultMeta copyWith({
    bool? biometricsEnabled,
    Uint8List? kdfSalt,
    KdfParams? kdfParams,
    WrappedKey? wrappedByMaster,
    WrappedKey? wrappedByRecovery,
  }) => VaultMeta(
    vaultId: vaultId,
    kdfSalt: kdfSalt ?? this.kdfSalt,
    kdfParams: kdfParams ?? this.kdfParams,
    wrappedByMaster: wrappedByMaster ?? this.wrappedByMaster,
    wrappedByRecovery: wrappedByRecovery ?? this.wrappedByRecovery,
    createdAt: createdAt,
    biometricsEnabled: biometricsEnabled ?? this.biometricsEnabled,
  );
}
