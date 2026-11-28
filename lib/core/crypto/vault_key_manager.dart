import 'dart:convert';
import 'dart:typed_data';

import 'package:sodium/sodium_sumo.dart';

import 'crypto_exceptions.dart';
import 'recovery_key.dart';
import 'wrapped_key.dart';

/// Creates the random vault key and wraps/unwraps it with the master key or
/// a recovery key, using libsodium `crypto_aead_xchacha20poly1305_ietf`.
///
/// Each wrapping uses distinct associated data, so a blob wrapped for one
/// purpose can never be accepted as the other.
class VaultKeyManager {
  VaultKeyManager(this._sodium);

  final Sodium _sodium;

  static final _masterAd = utf8.encode('arken/vault-key/master/v1');
  static final _recoveryAd = utf8.encode('arken/vault-key/recovery/v1');

  Aead get _aead => _sodium.crypto.aeadXChaCha20Poly1305IETF;

  /// Length of the vault key in bytes.
  int get vaultKeyBytes => _aead.keyBytes;

  /// New random vault key. The caller must [SecureKey.dispose] it.
  SecureKey generateVaultKey() => _aead.keygen();

  WrappedKey wrapWithMasterKey({
    required SecureKey vaultKey,
    required SecureKey masterKey,
  }) => _wrap(vaultKey, masterKey, _masterAd);

  /// Throws [DecryptionFailedException] if the master key is wrong (i.e. the
  /// password was wrong) or the blob was tampered with.
  SecureKey unwrapWithMasterKey({
    required WrappedKey wrapped,
    required SecureKey masterKey,
  }) => _unwrap(wrapped, masterKey, _masterAd);

  WrappedKey wrapWithRecoveryKey({
    required SecureKey vaultKey,
    required RecoveryKey recoveryKey,
  }) => _wrap(vaultKey, recoveryKey.key, _recoveryAd);

  /// Throws [DecryptionFailedException] if the recovery key is wrong or the
  /// blob was tampered with.
  SecureKey unwrapWithRecoveryKey({
    required WrappedKey wrapped,
    required RecoveryKey recoveryKey,
  }) => _unwrap(wrapped, recoveryKey.key, _recoveryAd);

  WrappedKey _wrap(SecureKey vaultKey, SecureKey wrappingKey, Uint8List ad) {
    _checkKey(vaultKey, 'vaultKey');
    _checkKey(wrappingKey, 'wrappingKey');
    final nonce = _sodium.randombytes.buf(_aead.nonceBytes);
    final cipherText = vaultKey.runUnlockedSync(
      (plain) => _aead.encrypt(
        message: plain,
        nonce: nonce,
        key: wrappingKey,
        additionalData: ad,
      ),
    );
    return WrappedKey(nonce: nonce, cipherText: cipherText);
  }

  SecureKey _unwrap(WrappedKey wrapped, SecureKey wrappingKey, Uint8List ad) {
    _checkKey(wrappingKey, 'wrappingKey');
    if (wrapped.nonce.length != _aead.nonceBytes ||
        wrapped.cipherText.length != _aead.keyBytes + _aead.aBytes) {
      throw const CryptoFormatException('Wrapped key has invalid length');
    }
    final Uint8List plain;
    try {
      plain = _aead.decrypt(
        cipherText: wrapped.cipherText,
        nonce: wrapped.nonce,
        key: wrappingKey,
        additionalData: ad,
      );
    } on SodiumException {
      throw const DecryptionFailedException();
    }
    try {
      return _sodium.secureCopy(plain);
    } finally {
      plain.fillRange(0, plain.length, 0);
    }
  }

  void _checkKey(SecureKey key, String name) {
    if (key.length != _aead.keyBytes) {
      throw ArgumentError.value(key.length, '$name.length', 'must be 32');
    }
  }
}
