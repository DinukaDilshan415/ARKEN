import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sodium/sodium_sumo.dart';

import 'package:arken/core/crypto/crypto.dart';
import 'package:arken/core/security/auto_lock.dart';
import 'package:arken/features/auth/domain/auth_exceptions.dart';
import 'package:arken/features/auth/domain/biometric_key_store.dart';

export 'package:arken/features/auth/domain/auth_exceptions.dart';
import 'package:arken/features/auth/domain/vault_meta.dart';

import 'auth_providers.dart';

/// Vault lifecycle: no vault → locked ⇄ unlocked.
class VaultState {
  const VaultState({this.meta, this.vaultKey, this.sessionId});

  final VaultMeta? meta;

  /// Present only while unlocked. Owned by [VaultController]; never select
  /// it in providers (comparing SecureKeys reads their memory, which is
  /// freed on lock). Watch [sessionId] instead.
  final SecureKey? vaultKey;

  /// Unique per unlock; null while locked. Providers that need the vault key
  /// watch this and then read [vaultKey].
  final int? sessionId;

  bool get hasVault => meta != null;
  bool get isUnlocked => vaultKey != null;
  bool get biometricsEnabled => meta?.biometricsEnabled ?? false;
}

enum BiometricUnlockResult { success, cancelled, invalidated }

/// The text typed is not a recovery key, or not this vault's.
class InvalidRecoveryKeyException implements Exception {
  const InvalidRecoveryKeyException({required this.malformed});

  /// True if it isn't a recovery key at all (typo, wrong length); false if
  /// it is well-formed but doesn't open this vault.
  final bool malformed;
}

final vaultControllerProvider = NotifierProvider<VaultController, VaultState>(
  VaultController.new,
);

class VaultController extends Notifier<VaultState> {
  /// The key currently owned by this controller. Tracked separately from
  /// [state] because Riverpod forbids reading state during disposal.
  SecureKey? _ownedKey;
  var _sessions = 0;
  final _sessionCleanups = <void Function()>[];

  @override
  VaultState build() {
    ref.onDispose(() {
      _endSession();
      _ownedKey?.dispose();
      _ownedKey = null;
    });
    return VaultState(meta: ref.read(initialVaultMetaProvider));
  }

  /// Persists a freshly set-up vault and leaves it unlocked.
  /// Takes ownership of [vaultKey].
  Future<void> createVault(VaultMeta meta, SecureKey vaultKey) async {
    try {
      await ref.read(vaultMetaRepositoryProvider).create(meta);
    } catch (_) {
      vaultKey.dispose();
      rethrow;
    }
    _setUnlocked(meta, vaultKey);
  }

  /// Throws [DecryptionFailedException] if the password is wrong.
  Future<void> unlockWithPassword(String password) async {
    final meta = _requireMeta();
    final masterKey = await ref
        .read(keyDerivationProvider)
        .deriveMasterKeyIsolated(
          password: password,
          salt: meta.kdfSalt,
          params: meta.kdfParams,
        );
    try {
      final vaultKey = ref
          .read(vaultKeyManagerProvider)
          .unwrapWithMasterKey(
            wrapped: meta.wrappedByMaster,
            masterKey: masterKey,
          );
      _setUnlocked(meta, vaultKey);
    } finally {
      masterKey.dispose();
    }
  }

  // ------------------------------------------------- recovery & password

  /// Checks [recoveryKey] against the vault without changing anything.
  /// Throws [InvalidRecoveryKeyException].
  void verifyRecoveryKey(String recoveryKey) =>
      _unwrapWithRecoveryKey(recoveryKey).dispose();

  /// "Forgot master password": opens the vault with the Recovery Kit and
  /// sets [newPassword] as the master password. The vault key — and so
  /// every item — stays the same; only its master-password wrapping is
  /// replaced (new salt). The recovery key keeps working.
  ///
  /// Throws [InvalidRecoveryKeyException]. Leaves the vault unlocked.
  Future<void> recoverWithRecoveryKey({
    required String recoveryKey,
    required String newPassword,
  }) async {
    final meta = _requireMeta();
    final vaultKey = _unwrapWithRecoveryKey(recoveryKey);
    try {
      final updated = await _rewrapMaster(meta, vaultKey, newPassword);
      _setUnlocked(updated, vaultKey);
    } catch (_) {
      vaultKey.dispose();
      rethrow;
    }
  }

  /// Changes the master password while unlocked. Throws
  /// [WrongMasterPasswordException] if [currentPassword] is wrong.
  Future<void> changeMasterPassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final meta = _requireMeta();
    final vaultKey = _ownedKey;
    if (vaultKey == null) throw StateError('Vault is locked');
    await _checkPassword(meta, currentPassword);
    final updated = await _rewrapMaster(meta, vaultKey, newPassword);
    state = VaultState(
      meta: updated,
      vaultKey: state.vaultKey,
      sessionId: state.sessionId,
    );
  }

  /// Replaces the Recovery Kit: a new recovery key wraps the vault key and
  /// the old kit stops working. Confirms [currentPassword] first (throws
  /// [WrongMasterPasswordException]). The caller shows the returned key
  /// once and must dispose it.
  Future<RecoveryKey> createNewRecoveryKey({
    required String currentPassword,
  }) async {
    final meta = _requireMeta();
    final vaultKey = _ownedKey;
    if (vaultKey == null) throw StateError('Vault is locked');
    await _checkPassword(meta, currentPassword);
    final recoveryKey = RecoveryKey.generate(ref.read(sodiumProvider));
    try {
      final wrapped = ref
          .read(vaultKeyManagerProvider)
          .wrapWithRecoveryKey(vaultKey: vaultKey, recoveryKey: recoveryKey);
      await ref.read(vaultMetaRepositoryProvider).updateRecoveryKey(wrapped);
      state = VaultState(
        meta: meta.copyWith(wrappedByRecovery: wrapped),
        vaultKey: state.vaultKey,
        sessionId: state.sessionId,
      );
      return recoveryKey;
    } catch (_) {
      recoveryKey.dispose();
      rethrow;
    }
  }

  /// Permanently deletes the vault from this device: its database, every
  /// encrypted file, the biometric key and the vault record. Used when the
  /// master password *and* the Recovery Kit are lost (zero-knowledge: the
  /// data cannot be decrypted without them) or from Settings.
  ///
  /// [deleteFiles] removes the vault's files once the database is closed.
  Future<void> eraseVault({
    required Future<void> Function(String vaultId) deleteFiles,
    Future<void> Function()? closeDatabase,
  }) async {
    final meta = _requireMeta();
    lock();
    await closeDatabase?.call();
    try {
      await ref.read(biometricKeyStoreProvider).clear(vaultId: meta.vaultId);
    } on Exception {
      // The secure-storage entry is useless without the vault anyway.
    }
    await deleteFiles(meta.vaultId);
    await ref.read(vaultMetaRepositoryProvider).delete();
    state = const VaultState();
  }

  SecureKey _unwrapWithRecoveryKey(String input) {
    final meta = _requireMeta();
    final RecoveryKey recoveryKey;
    try {
      recoveryKey = RecoveryKey.parse(ref.read(sodiumProvider), input);
    } on CryptoFormatException {
      throw const InvalidRecoveryKeyException(malformed: true);
    }
    try {
      return ref
          .read(vaultKeyManagerProvider)
          .unwrapWithRecoveryKey(
            wrapped: meta.wrappedByRecovery,
            recoveryKey: recoveryKey,
          );
    } on CryptoException {
      throw const InvalidRecoveryKeyException(malformed: false);
    } finally {
      recoveryKey.dispose();
    }
  }

  /// New salt, current KDF parameters, vault key wrapped with the new
  /// master key; persisted before it is returned.
  Future<VaultMeta> _rewrapMaster(
    VaultMeta meta,
    SecureKey vaultKey,
    String newPassword,
  ) async {
    final kdf = ref.read(keyDerivationProvider);
    final params = ref.read(kdfParamsProvider);
    final salt = kdf.generateSalt();
    final masterKey = await kdf.deriveMasterKeyIsolated(
      password: newPassword,
      salt: salt,
      params: params,
    );
    try {
      final wrapped = ref
          .read(vaultKeyManagerProvider)
          .wrapWithMasterKey(vaultKey: vaultKey, masterKey: masterKey);
      await ref
          .read(vaultMetaRepositoryProvider)
          .updateMasterKey(
            kdfSalt: salt,
            kdfParams: params,
            wrappedByMaster: wrapped,
          );
      return meta.copyWith(
        kdfSalt: salt,
        kdfParams: params,
        wrappedByMaster: wrapped,
      );
    } finally {
      masterKey.dispose();
    }
  }

  Future<void> _checkPassword(VaultMeta meta, String password) async {
    final masterKey = await ref
        .read(keyDerivationProvider)
        .deriveMasterKeyIsolated(
          password: password,
          salt: meta.kdfSalt,
          params: meta.kdfParams,
        );
    try {
      ref
          .read(vaultKeyManagerProvider)
          .unwrapWithMasterKey(
            wrapped: meta.wrappedByMaster,
            masterKey: masterKey,
          )
          .dispose();
    } on CryptoException {
      throw const WrongMasterPasswordException();
    } finally {
      masterKey.dispose();
    }
  }

  // ------------------------------------------------------------ biometrics

  Future<BiometricUnlockResult> unlockWithBiometrics() async {
    final meta = _requireMeta();
    if (!meta.biometricsEnabled) return BiometricUnlockResult.invalidated;
    final store = ref.read(biometricKeyStoreProvider);
    try {
      final vaultKey = await store.read(vaultId: meta.vaultId);
      if (vaultKey == null) return BiometricUnlockResult.cancelled;
      _setUnlocked(meta, vaultKey);
      return BiometricUnlockResult.success;
    } on BiometricKeyInvalidatedException {
      await store.clear(vaultId: meta.vaultId);
      await _setBiometricsFlag(meta, enabled: false);
      return BiometricUnlockResult.invalidated;
    }
  }

  /// Stores a biometric-gated copy of the vault key. Must be unlocked.
  /// Returns false if the user cancelled the biometric check.
  Future<bool> enableBiometrics() async {
    final meta = _requireMeta();
    final vaultKey = state.vaultKey;
    if (vaultKey == null) throw StateError('Vault is locked');
    // The OS prompt may background the app; that isn't the user leaving.
    final stored = await ref
        .read(autoLockGuardProvider)
        .run(
          () => ref
              .read(biometricKeyStoreProvider)
              .store(vaultId: meta.vaultId, vaultKey: vaultKey),
        );
    if (stored) await _setBiometricsFlag(meta, enabled: true);
    return stored;
  }

  Future<void> disableBiometrics() async {
    final meta = _requireMeta();
    await ref.read(biometricKeyStoreProvider).clear(vaultId: meta.vaultId);
    await _setBiometricsFlag(meta, enabled: false);
  }

  /// Registers [cleanup] to run synchronously when the current unlock
  /// session ends (lock, re-unlock or disposal).
  ///
  /// Riverpod rebuilds dependent providers lazily, so session resources
  /// (decrypted caches, key copies, the vault database) use this to be torn
  /// down the moment the vault locks rather than at some later rebuild.
  void onSessionEnd(void Function() cleanup) {
    if (_ownedKey == null) {
      cleanup();
      return;
    }
    _sessionCleanups.add(cleanup);
  }

  /// Ends the current session's resources (repositories, the vault
  /// database), runs [whileClosed] with nothing holding the database open,
  /// then starts a fresh session with the same vault key. Used to swap in a
  /// restored database. Stays locked if the vault was locked meanwhile.
  Future<void> rebuildSession(Future<void> Function() whileClosed) async {
    final key = _ownedKey;
    final meta = state.meta;
    if (key == null || meta == null) throw StateError('Vault is locked');
    _endSession();
    // Unlocked but without a session: session providers report locked and
    // nothing reopens the database until the swap is done.
    state = VaultState(meta: meta, vaultKey: key);
    try {
      await whileClosed();
    } finally {
      if (identical(_ownedKey, key)) {
        state = VaultState(meta: meta, vaultKey: key, sessionId: ++_sessions);
      }
    }
  }

  /// Ends the session: wipes session resources and the in-memory vault key.
  void lock() {
    final key = _ownedKey;
    if (key == null) return;
    _endSession();
    _ownedKey = null;
    state = VaultState(meta: state.meta);
    key.dispose();
  }

  void _endSession() {
    final cleanups = List.of(_sessionCleanups);
    _sessionCleanups.clear();
    for (final cleanup in cleanups) {
      try {
        cleanup();
      } catch (_) {
        // One failing cleanup must not stop the others.
      }
    }
  }

  void _setUnlocked(VaultMeta meta, SecureKey vaultKey) {
    if (_ownedKey != null) _endSession();
    final previous = _ownedKey;
    _ownedKey = vaultKey;
    state = VaultState(meta: meta, vaultKey: vaultKey, sessionId: ++_sessions);
    if (previous != null && !identical(previous, vaultKey)) {
      previous.dispose();
    }
  }

  Future<void> _setBiometricsFlag(
    VaultMeta meta, {
    required bool enabled,
  }) async {
    await ref
        .read(vaultMetaRepositoryProvider)
        .setBiometricsEnabled(enabled: enabled);
    state = VaultState(
      meta: meta.copyWith(biometricsEnabled: enabled),
      vaultKey: state.vaultKey,
      sessionId: state.sessionId,
    );
  }

  VaultMeta _requireMeta() {
    final meta = state.meta;
    if (meta == null) throw StateError('No vault');
    return meta;
  }
}
