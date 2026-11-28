import 'dart:typed_data';

import 'package:sodium/sodium_sumo.dart';

import 'kdf_params.dart';

/// Derives the 32-byte master key from the master password with Argon2id
/// (libsodium `crypto_pwhash`, `ALG_ARGON2ID13`).
class KeyDerivation {
  KeyDerivation(this._sodium);

  final SodiumSumo _sodium;

  /// Length of the derived master key in bytes.
  static const masterKeyBytes = 32;

  /// Salt length required by libsodium (`crypto_pwhash_SALTBYTES`).
  int get saltBytes => _sodium.crypto.pwhash.saltBytes;

  /// Fresh random salt; generate one per vault and store it with the params.
  Uint8List generateSalt() => _sodium.randombytes.buf(saltBytes);

  /// Derives the master key. Blocks for as long as Argon2id runs, so use
  /// [deriveMasterKeyIsolated] from UI code.
  ///
  /// The caller owns the returned key and must [SecureKey.dispose] it.
  SecureKey deriveMasterKey({
    required String password,
    required Uint8List salt,
    KdfParams params = KdfParams.defaults,
  }) {
    if (password.isEmpty) {
      throw ArgumentError.value('', 'password', 'must not be empty');
    }
    if (salt.length != saltBytes) {
      throw ArgumentError.value(
        salt.length,
        'salt.length',
        'must be $saltBytes',
      );
    }
    params.validate();

    return _sodium.crypto.pwhash.callStr(
      outLen: masterKeyBytes,
      password: password,
      salt: salt,
      opsLimit: params.opsLimit,
      memLimit: params.memLimit,
      alg: CryptoPwhashAlgorithm.argon2id13,
    );
  }

  /// Same as [deriveMasterKey], but runs on a background isolate.
  Future<SecureKey> deriveMasterKeyIsolated({
    required String password,
    required Uint8List salt,
    KdfParams params = KdfParams.defaults,
  }) {
    // Validate on the calling isolate so errors surface synchronously-ish
    // with clear stack traces.
    if (password.isEmpty) {
      throw ArgumentError.value('', 'password', 'must not be empty');
    }
    params.validate();
    final saltCopy = Uint8List.fromList(salt);
    return _sodium.runIsolated(
      (_, _) =>
          deriveMasterKey(password: password, salt: saltCopy, params: params),
    );
  }
}
