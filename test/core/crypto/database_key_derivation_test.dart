import 'dart:typed_data';

import 'package:arken/core/crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sodium/sodium_sumo.dart';

import 'test_helpers.dart';

void main() {
  late SodiumSumo sodium;
  late DatabaseKeyDerivation kdf;

  setUpAll(() async {
    sodium = await initSodium();
    kdf = DatabaseKeyDerivation(sodium);
  });

  group('libsodium HKDF-SHA256 (as used here)', () {
    test('matches RFC 5869 test case 3 (empty salt and info)', () {
      final hkdf = sodium.crypto.kdfHkdfSha256;
      final ikm = Uint8List.fromList(List.filled(22, 0x0b));
      final prk = hkdf.extract(ikm: ikm);
      expect(
        sodium.bin2hex(prk.extractBytes()),
        '19ef24a32c717b167f33a91d6f648bdf96596776afdb6377ac434c1c293ccb04',
      );
      final okm = hkdf.expand(masterKey: prk, context: '', outLen: 42);
      expect(
        sodium.bin2hex(okm.extractBytes()),
        '8da4e775a563c18f715f802a063c5a31b8a11f5c5ee1879ec3454e5f3c738d2d'
        '9d201395faa4b61a96c8',
      );
    });
  });

  group('DatabaseKeyDerivation', () {
    test('derives a 32-byte key', () {
      expect(kdf.deriveDatabaseKey(sodium.secureRandom(32)).length, 32);
    });

    test('is deterministic', () {
      final vaultKey = sodium.secureRandom(32);
      expect(
        keyBytes(kdf.deriveDatabaseKey(vaultKey)),
        keyBytes(kdf.deriveDatabaseKey(vaultKey)),
      );
    });

    test('differs from the vault key itself', () {
      final vaultKey = sodium.secureRandom(32);
      expect(
        keyBytes(kdf.deriveDatabaseKey(vaultKey)),
        isNot(keyBytes(vaultKey)),
      );
    });

    test('different vault keys give different database keys', () {
      expect(
        keyBytes(kdf.deriveDatabaseKey(sodium.secureRandom(32))),
        isNot(keyBytes(kdf.deriveDatabaseKey(sodium.secureRandom(32)))),
      );
    });

    test('equals HKDF-SHA256(extract(vaultKey), info=context)', () {
      final vaultKey = sodium.secureRandom(32);
      final hkdf = sodium.crypto.kdfHkdfSha256;
      final expected = hkdf.expand(
        masterKey: hkdf.extract(ikm: keyBytes(vaultKey)),
        context: DatabaseKeyDerivation.context,
        outLen: 32,
      );
      expect(keyBytes(kdf.deriveDatabaseKey(vaultKey)), keyBytes(expected));
    });

    test('hex form is 64 lowercase hex chars of the same key', () {
      final vaultKey = sodium.secureRandom(32);
      final hex = kdf.deriveDatabaseKeyHex(vaultKey);
      expect(hex, matches(RegExp(r'^[0-9a-f]{64}$')));
      expect(hex, sodium.bin2hex(keyBytes(kdf.deriveDatabaseKey(vaultKey))));
    });

    test('rejects keys of the wrong size', () {
      expect(
        () => kdf.deriveDatabaseKey(sodium.secureRandom(16)),
        throwsArgumentError,
      );
    });
  });
}
