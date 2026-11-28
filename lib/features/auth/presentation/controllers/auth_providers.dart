import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:arken/core/crypto/crypto.dart';
import 'package:arken/core/database/database_provider.dart';
import 'package:arken/features/auth/data/drift_vault_meta_repository.dart';
import 'package:arken/features/auth/data/platform_biometric_key_store.dart';
import 'package:arken/features/auth/domain/biometric_key_store.dart';
import 'package:arken/features/auth/domain/vault_meta.dart';
import 'package:arken/features/auth/domain/vault_meta_repository.dart';

/// The vault metadata loaded at startup (null = no vault yet).
/// Overridden in `main()` so routing knows the state synchronously.
final initialVaultMetaProvider = Provider<VaultMeta?>(
  (ref) => throw UnimplementedError('initialVaultMetaProvider not overridden'),
);

final vaultMetaRepositoryProvider = Provider<VaultMetaRepository>(
  (ref) => DriftVaultMetaRepository(ref.watch(metaDatabaseProvider)),
);

final biometricKeyStoreProvider = Provider<BiometricKeyStore>(
  (ref) => PlatformBiometricKeyStore(ref.watch(sodiumProvider)),
);

final biometricAvailabilityProvider = FutureProvider<BiometricAvailability>(
  (ref) => ref.watch(biometricKeyStoreProvider).availability(),
);

/// Argon2id cost for *new* vaults (existing vaults keep their stored
/// params). Phones get 64 MiB to avoid memory pressure on low-end devices.
final kdfParamsProvider = Provider<KdfParams>((ref) {
  if (Platform.isAndroid || Platform.isIOS) {
    return const KdfParams(opsLimit: 3, memLimit: 64 * 1024 * 1024);
  }
  return KdfParams.moderate;
});
