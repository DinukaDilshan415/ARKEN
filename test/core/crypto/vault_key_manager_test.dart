import 'dart:typed_data';

import 'package:arken/core/crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sodium/sodium_sumo.dart';

import 'test_helpers.dart';

void main() {
  late SodiumSumo sodium;
  late VaultKeyManager manager;
  late KeyDerivation kdf;

  setUpAll(() async {
    sodium = await initSodium();
    manager = VaultKeyManager(sodium);
    kdf = KeyDerivation(sodium);
  });

  SecureKey randomKey() => sodium.secureRandom(32);

  Matcher throwsDecryptionFailed() => throwsA(isA<DecryptionFailedException>());

  group('generateVaultKey', () {
    test('returns unique 32-byte keys', () {
      final a = manager.generateVaultKey();
      final b = manager.generateVaultKey();
      expect(a.length, 32);
      expect(manager.vaultKeyBytes, 32);
      expect(keyBytes(a), isNot(keyBytes(b)));
    });
  });

  group('master key wrapping', () {
    test('round-trip', () {
      final vaultKey = manager.generateVaultKey();
      final masterKey = randomKey();
      final wrapped = manager.wrapWithMasterKey(
        vaultKey: vaultKey,
        masterKey: masterKey,
      );
      final unwrapped = manager.unwrapWithMasterKey(
        wrapped: wrapped,
        masterKey: masterKey,
      );
      expect(keyBytes(unwrapped), keyBytes(vaultKey));
    });

    test('wrapped bytes do not contain the vault key', () {
      final vaultKey = manager.generateVaultKey();
      final wrapped = manager.wrapWithMasterKey(
        vaultKey: vaultKey,
        masterKey: randomKey(),
      );
      expect(wrapped.cipherText.sublist(0, 32), isNot(keyBytes(vaultKey)));
      expect(wrapped.cipherText, hasLength(32 + 16));
      expect(wrapped.nonce, hasLength(24));
    });

    test('uses a fresh nonce for every wrap', () {
      final vaultKey = manager.generateVaultKey();
      final masterKey = randomKey();
      final a = manager.wrapWithMasterKey(
        vaultKey: vaultKey,
        masterKey: masterKey,
      );
      final b = manager.wrapWithMasterKey(
        vaultKey: vaultKey,
        masterKey: masterKey,
      );
      expect(a.nonce, isNot(b.nonce));
      expect(a.cipherText, isNot(b.cipherText));
    });

    test('wrong password fails (end-to-end with Argon2id)', () {
      final salt = kdf.generateSalt();
      SecureKey deriveFrom(String pw) => kdf.deriveMasterKey(
        password: pw,
        salt: salt,
        params: KdfParams.interactive,
      );

      final vaultKey = manager.generateVaultKey();
      final wrapped = manager.wrapWithMasterKey(
        vaultKey: vaultKey,
        masterKey: deriveFrom('correct password'),
      );

      expect(
        () => manager.unwrapWithMasterKey(
          wrapped: wrapped,
          masterKey: deriveFrom('wrong password'),
        ),
        throwsDecryptionFailed(),
      );
      expect(
        keyBytes(
          manager.unwrapWithMasterKey(
            wrapped: wrapped,
            masterKey: deriveFrom('correct password'),
          ),
        ),
        keyBytes(vaultKey),
      );
    });

    test('tampering with any byte of nonce or ciphertext fails', () {
      final masterKey = randomKey();
      final wrapped = manager.wrapWithMasterKey(
        vaultKey: manager.generateVaultKey(),
        masterKey: masterKey,
      );
      for (var i = 0; i < wrapped.nonce.length; i++) {
        final bad = WrappedKey(
          nonce: flipBit(wrapped.nonce, i),
          cipherText: wrapped.cipherText,
        );
        expect(
          () => manager.unwrapWithMasterKey(wrapped: bad, masterKey: masterKey),
          throwsDecryptionFailed(),
          reason: 'nonce byte $i',
        );
      }
      for (var i = 0; i < wrapped.cipherText.length; i++) {
        final bad = WrappedKey(
          nonce: wrapped.nonce,
          cipherText: flipBit(wrapped.cipherText, i),
        );
        expect(
          () => manager.unwrapWithMasterKey(wrapped: bad, masterKey: masterKey),
          throwsDecryptionFailed(),
          reason: 'ciphertext byte $i',
        );
      }
    });

    test('truncated ciphertext is rejected', () {
      final masterKey = randomKey();
      final wrapped = manager.wrapWithMasterKey(
        vaultKey: manager.generateVaultKey(),
        masterKey: masterKey,
      );
      final bad = WrappedKey(
        nonce: wrapped.nonce,
        cipherText: wrapped.cipherText.sublist(0, 40),
      );
      expect(
        () => manager.unwrapWithMasterKey(wrapped: bad, masterKey: masterKey),
        throwsA(isA<CryptoFormatException>()),
      );
    });

    test('rejects keys of the wrong size', () {
      expect(
        () => manager.wrapWithMasterKey(
          vaultKey: sodium.secureRandom(16),
          masterKey: randomKey(),
        ),
        throwsArgumentError,
      );
      expect(
        () => manager.wrapWithMasterKey(
          vaultKey: manager.generateVaultKey(),
          masterKey: sodium.secureRandom(64),
        ),
        throwsArgumentError,
      );
    });
  });

  group('recovery key wrapping', () {
    test('round-trip, including via the display string', () {
      final vaultKey = manager.generateVaultKey();
      final recovery = RecoveryKey.generate(sodium);
      final wrapped = manager.wrapWithRecoveryKey(
        vaultKey: vaultKey,
        recoveryKey: recovery,
      );

      final typedIn = RecoveryKey.parse(sodium, recovery.toDisplayString());
      final unwrapped = manager.unwrapWithRecoveryKey(
        wrapped: wrapped,
        recoveryKey: typedIn,
      );
      expect(keyBytes(unwrapped), keyBytes(vaultKey));
    });

    test('wrong recovery key fails', () {
      final wrapped = manager.wrapWithRecoveryKey(
        vaultKey: manager.generateVaultKey(),
        recoveryKey: RecoveryKey.generate(sodium),
      );
      expect(
        () => manager.unwrapWithRecoveryKey(
          wrapped: wrapped,
          recoveryKey: RecoveryKey.generate(sodium),
        ),
        throwsDecryptionFailed(),
      );
    });

    test('tampered recovery-wrapped key fails', () {
      final recovery = RecoveryKey.generate(sodium);
      final wrapped = manager.wrapWithRecoveryKey(
        vaultKey: manager.generateVaultKey(),
        recoveryKey: recovery,
      );
      final bad = WrappedKey(
        nonce: wrapped.nonce,
        cipherText: flipBit(wrapped.cipherText, 5),
      );
      expect(
        () =>
            manager.unwrapWithRecoveryKey(wrapped: bad, recoveryKey: recovery),
        throwsDecryptionFailed(),
      );
    });
  });

  group('domain separation', () {
    test('a master-wrapped blob cannot be unwrapped as recovery, '
        'and vice versa, even with identical key bytes', () {
      final vaultKey = manager.generateVaultKey();
      final recovery = RecoveryKey.generate(sodium);
      final sameBytes = recovery.key.copy();

      final asMaster = manager.wrapWithMasterKey(
        vaultKey: vaultKey,
        masterKey: sameBytes,
      );
      final asRecovery = manager.wrapWithRecoveryKey(
        vaultKey: vaultKey,
        recoveryKey: recovery,
      );

      expect(
        () => manager.unwrapWithRecoveryKey(
          wrapped: asMaster,
          recoveryKey: recovery,
        ),
        throwsDecryptionFailed(),
      );
      expect(
        () => manager.unwrapWithMasterKey(
          wrapped: asRecovery,
          masterKey: sameBytes,
        ),
        throwsDecryptionFailed(),
      );
    });
  });

  group('WrappedKey serialization', () {
    test('bytes round-trip and still unwrap', () {
      final vaultKey = manager.generateVaultKey();
      final masterKey = randomKey();
      final wrapped = manager.wrapWithMasterKey(
        vaultKey: vaultKey,
        masterKey: masterKey,
      );
      final bytes = wrapped.toBytes();
      expect(bytes, hasLength(1 + 24 + 48));
      expect(bytes[0], WrappedKey.formatVersion);

      final restored = WrappedKey.fromBytes(bytes);
      expect(restored.nonce, wrapped.nonce);
      expect(restored.cipherText, wrapped.cipherText);
      expect(
        keyBytes(
          manager.unwrapWithMasterKey(wrapped: restored, masterKey: masterKey),
        ),
        keyBytes(vaultKey),
      );
    });

    test('rejects unknown version and short input', () {
      final bytes = manager
          .wrapWithMasterKey(
            vaultKey: manager.generateVaultKey(),
            masterKey: randomKey(),
          )
          .toBytes();
      expect(
        () => WrappedKey.fromBytes(Uint8List.fromList([2, ...bytes.skip(1)])),
        throwsA(isA<CryptoFormatException>()),
      );
      expect(
        () => WrappedKey.fromBytes(bytes.sublist(0, 30)),
        throwsA(isA<CryptoFormatException>()),
      );
      expect(
        () => WrappedKey.fromBytes(Uint8List(0)),
        throwsA(isA<CryptoFormatException>()),
      );
    });
  });
}
