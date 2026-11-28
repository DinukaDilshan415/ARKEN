import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sodium/sodium_sumo.dart';

import 'package:arken/core/crypto/crypto.dart';
import 'package:arken/features/auth/domain/vault_meta.dart';

import 'auth_providers.dart';
import 'vault_controller.dart';

/// A vault that has been set up in memory (steps 1–2) but not yet saved.
/// Nothing is persisted until the user confirms they saved the recovery kit.
class VaultSetup {
  const VaultSetup({
    required this.meta,
    required this.vaultKey,
    required this.recoveryKey,
  });

  final VaultMeta meta;
  final SecureKey vaultKey;
  final RecoveryKey recoveryKey;
}

final vaultSetupProvider = NotifierProvider<VaultSetupController, VaultSetup?>(
  VaultSetupController.new,
);

class VaultSetupController extends Notifier<VaultSetup?> {
  /// Mirrors [state] so keys can be wiped during disposal, when Riverpod
  /// forbids reading state.
  VaultSetup? _current;

  @override
  VaultSetup? build() {
    ref.onDispose(_disposeKeys);
    return null;
  }

  /// Step 1: derives the master key (Argon2id, off the UI isolate) and
  /// creates the vault key, recovery key and both wrappings.
  Future<void> start(String password) async {
    discard();
    final sodium = ref.read(sodiumProvider);
    final kdf = ref.read(keyDerivationProvider);
    final keys = ref.read(vaultKeyManagerProvider);
    final params = ref.read(kdfParamsProvider);

    final salt = kdf.generateSalt();
    final masterKey = await kdf.deriveMasterKeyIsolated(
      password: password,
      salt: salt,
      params: params,
    );
    final vaultKey = keys.generateVaultKey();
    final recoveryKey = RecoveryKey.generate(sodium);
    try {
      final meta = VaultMeta(
        vaultId: sodium.bin2hex(sodium.randombytes.buf(16)),
        kdfSalt: salt,
        kdfParams: params,
        wrappedByMaster: keys.wrapWithMasterKey(
          vaultKey: vaultKey,
          masterKey: masterKey,
        ),
        wrappedByRecovery: keys.wrapWithRecoveryKey(
          vaultKey: vaultKey,
          recoveryKey: recoveryKey,
        ),
        createdAt: DateTime.now().toUtc(),
      );
      state = _current = VaultSetup(
        meta: meta,
        vaultKey: vaultKey,
        recoveryKey: recoveryKey,
      );
    } catch (_) {
      vaultKey.dispose();
      recoveryKey.dispose();
      rethrow;
    } finally {
      masterKey.dispose();
    }
  }

  /// Step 2 confirmed: saves the vault and unlocks it.
  Future<void> complete() async {
    final setup = _current;
    if (setup == null) throw StateError('No vault setup in progress');
    await ref
        .read(vaultControllerProvider.notifier)
        .createVault(setup.meta, setup.vaultKey.copy());
    discard();
  }

  /// Abandons the setup and wipes its keys.
  void discard() {
    _disposeKeys();
    state = null;
  }

  void _disposeKeys() {
    final setup = _current;
    _current = null;
    if (setup == null) return;
    setup.vaultKey.dispose();
    setup.recoveryKey.dispose();
  }
}
