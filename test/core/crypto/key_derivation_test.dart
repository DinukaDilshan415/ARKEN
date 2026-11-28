import 'dart:convert';
import 'dart:typed_data';

import 'package:arken/core/crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sodium/sodium_sumo.dart';

import 'test_helpers.dart';

/// Tests use the cheapest accepted params to stay fast.
const _params = KdfParams.interactive;

void main() {
  late SodiumSumo sodium;
  late KeyDerivation kdf;

  setUpAll(() async {
    sodium = await initSodium();
    kdf = KeyDerivation(sodium);
  });

  SecureKey derive(String password, Uint8List salt, [KdfParams p = _params]) =>
      kdf.deriveMasterKey(password: password, salt: salt, params: p);

  group('KeyDerivation', () {
    test('generateSalt returns 16 random bytes', () {
      final a = kdf.generateSalt();
      final b = kdf.generateSalt();
      expect(a, hasLength(16));
      expect(kdf.saltBytes, 16);
      expect(a, isNot(equals(b)));
    });

    test('derives a 32-byte key', () {
      final key = derive('correct horse', kdf.generateSalt());
      expect(key.length, 32);
      key.dispose();
    });

    test('is deterministic for the same password, salt and params', () {
      final salt = kdf.generateSalt();
      expect(
        keyBytes(derive('hunter2!', salt)),
        keyBytes(derive('hunter2!', salt)),
      );
    });

    test('wrong password yields a different key', () {
      final salt = kdf.generateSalt();
      expect(
        keyBytes(derive('hunter2!', salt)),
        isNot(keyBytes(derive('hunter2?', salt))),
      );
    });

    test('different salt yields a different key', () {
      expect(
        keyBytes(derive('hunter2!', kdf.generateSalt())),
        isNot(keyBytes(derive('hunter2!', kdf.generateSalt()))),
      );
    });

    test('different params yield a different key', () {
      final salt = kdf.generateSalt();
      const other = KdfParams(opsLimit: 3, memLimit: 64 * 1024 * 1024);
      expect(
        keyBytes(derive('hunter2!', salt)),
        isNot(keyBytes(derive('hunter2!', salt, other))),
      );
    });

    test('supports unicode passwords', () {
      final salt = kdf.generateSalt();
      final a = keyBytes(derive('pässwörd 🔐 මුරපදය', salt));
      expect(a, keyBytes(derive('pässwörd 🔐 මුරපදය', salt)));
      expect(a, isNot(keyBytes(derive('passwörd 🔐 මුරපදය', salt))));
    });

    test('really uses Argon2id with the given params '
        '(matches libsodium crypto_pwhash_str output)', () {
      // crypto_pwhash_str encodes "$argon2id$v=19$m=<KiB>,t=<ops>,p=1$salt$hash"
      // with a 32-byte hash. Re-deriving with that salt must give that hash.
      const password = 'known-answer check';
      final encoded = sodium.crypto.pwhash.str(
        password: password,
        opsLimit: _params.opsLimit,
        memLimit: _params.memLimit,
      );
      final parts = encoded.split(r'$');
      expect(parts[1], 'argon2id');
      expect(
        parts[3],
        'm=${_params.memLimit ~/ 1024},t=${_params.opsLimit},p=1',
      );
      final salt = base64.decode(base64.normalize(parts[4]));
      final expected = base64.decode(base64.normalize(parts[5]));

      expect(keyBytes(derive(password, salt)), expected);
    });

    test('isolated derivation matches synchronous derivation', () async {
      final salt = kdf.generateSalt();
      final isolated = await kdf.deriveMasterKeyIsolated(
        password: 'hunter2!',
        salt: salt,
        params: _params,
      );
      expect(keyBytes(isolated), keyBytes(derive('hunter2!', salt)));
    });

    test('rejects empty password', () {
      expect(() => derive('', kdf.generateSalt()), throwsArgumentError);
      expect(
        () => kdf.deriveMasterKeyIsolated(
          password: '',
          salt: kdf.generateSalt(),
          params: _params,
        ),
        throwsArgumentError,
      );
    });

    test('rejects wrong salt length', () {
      expect(() => derive('pw', Uint8List(8)), throwsArgumentError);
      expect(() => derive('pw', Uint8List(32)), throwsArgumentError);
    });

    test('rejects params below the minimum', () {
      expect(
        () => derive(
          'pw',
          kdf.generateSalt(),
          const KdfParams(opsLimit: 1, memLimit: 8192),
        ),
        throwsArgumentError,
      );
    });
  });
}
