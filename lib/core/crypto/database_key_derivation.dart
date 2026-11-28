import 'package:sodium/sodium.dart';

/// Derives the vault database's SQLCipher key from the vault key with
/// HKDF-SHA256 (libsodium `crypto_kdf_hkdf_sha256_extract` / `_expand`).
///
/// Using a derived key (rather than the vault key itself) keeps the two
/// uses cryptographically independent.
class DatabaseKeyDerivation {
  DatabaseKeyDerivation(this._sodium);

  final Sodium _sodium;

  /// HKDF `info` for the vault database key. Changing it changes the key.
  static const context = 'arken/vault-db/sqlcipher/v1';

  static const keyBytes = 32;

  KdfHkdf get _hkdf => _sodium.crypto.kdfHkdfSha256;

  /// Returns a 32-byte SQLCipher key. The caller must dispose it.
  SecureKey deriveDatabaseKey(SecureKey vaultKey) {
    if (vaultKey.length != 32) {
      throw ArgumentError.value(vaultKey.length, 'vaultKey.length');
    }
    final prk = vaultKey.runUnlockedSync((ikm) => _hkdf.extract(ikm: ikm));
    try {
      return _hkdf.expand(masterKey: prk, context: context, outLen: keyBytes);
    } finally {
      prk.dispose();
    }
  }

  /// The derived key as lowercase hex, the form SQLCipher's raw-key PRAGMA
  /// needs. Strings can't be wiped, so keep the result short-lived.
  String deriveDatabaseKeyHex(SecureKey vaultKey) {
    final key = deriveDatabaseKey(vaultKey);
    try {
      return key.runUnlockedSync(_sodium.bin2hex);
    } finally {
      key.dispose();
    }
  }
}
