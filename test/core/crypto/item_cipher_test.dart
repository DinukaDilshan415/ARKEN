import 'dart:convert';
import 'dart:typed_data';

import 'package:arken/core/crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sodium/sodium_sumo.dart';

import 'test_helpers.dart';

void main() {
  late SodiumSumo sodium;
  late ItemCipher cipher;
  late SecureKey vaultKey;

  setUpAll(() async {
    sodium = await initSodium();
    cipher = ItemCipher(sodium);
    vaultKey = VaultKeyManager(sodium).generateVaultKey();
  });

  const itemId = 'item-0001';
  final sample = <String, Object?>{
    'type': 'login',
    'title': 'Bank 🏦',
    'username': 'nimal@example.com',
    'password': 'S3cr3t!ශ්‍රී',
    'tags': ['finance', 'important'],
    'meta': {'favorite': true, 'uses': 3, 'notes': null, 'score': 1.5},
  };

  Matcher throwsDecryptionFailed() => throwsA(isA<DecryptionFailedException>());

  group('ItemCipher', () {
    test('round-trip preserves nested JSON exactly', () {
      final enc = cipher.encrypt(
        json: sample,
        itemId: itemId,
        vaultKey: vaultKey,
      );
      final dec = cipher.decrypt(item: enc, itemId: itemId, vaultKey: vaultKey);
      expect(dec, sample);
    });

    test('round-trip of an empty object', () {
      final enc = cipher.encrypt(json: {}, itemId: itemId, vaultKey: vaultKey);
      expect(
        cipher.decrypt(item: enc, itemId: itemId, vaultKey: vaultKey),
        isEmpty,
      );
    });

    test('round-trip of a large item', () {
      final big = {'notes': 'x' * 200000};
      final enc = cipher.encrypt(json: big, itemId: itemId, vaultKey: vaultKey);
      expect(
        cipher.decrypt(item: enc, itemId: itemId, vaultKey: vaultKey),
        big,
      );
    });

    test('ciphertext does not contain the plaintext', () {
      final enc = cipher.encrypt(
        json: sample,
        itemId: itemId,
        vaultKey: vaultKey,
      );
      final asText = latin1.decode(enc.toBytes(), allowInvalid: true);
      expect(asText, isNot(contains('nimal@example.com')));
      expect(asText, isNot(contains('login')));
    });

    test('random 24-byte nonce per encryption', () {
      final seen = <String>{};
      for (var i = 0; i < 100; i++) {
        final enc = cipher.encrypt(
          json: sample,
          itemId: itemId,
          vaultKey: vaultKey,
        );
        expect(enc.nonce, hasLength(24));
        expect(seen.add(base64.encode(enc.nonce)), isTrue);
      }
    });

    test('same item encrypted twice gives different ciphertexts', () {
      final a = cipher.encrypt(
        json: sample,
        itemId: itemId,
        vaultKey: vaultKey,
      );
      final b = cipher.encrypt(
        json: sample,
        itemId: itemId,
        vaultKey: vaultKey,
      );
      expect(a.cipherText, isNot(b.cipherText));
    });

    test('wrong vault key fails', () {
      final enc = cipher.encrypt(
        json: sample,
        itemId: itemId,
        vaultKey: vaultKey,
      );
      expect(
        () => cipher.decrypt(
          item: enc,
          itemId: itemId,
          vaultKey: sodium.secureRandom(32),
        ),
        throwsDecryptionFailed(),
      );
    });

    test('tampering with any byte of nonce or ciphertext fails', () {
      final enc = cipher.encrypt(
        json: {'p': 'secret'},
        itemId: itemId,
        vaultKey: vaultKey,
      );
      for (var i = 0; i < enc.nonce.length; i++) {
        final bad = EncryptedItem(
          nonce: flipBit(enc.nonce, i),
          cipherText: enc.cipherText,
        );
        expect(
          () => cipher.decrypt(item: bad, itemId: itemId, vaultKey: vaultKey),
          throwsDecryptionFailed(),
          reason: 'nonce byte $i',
        );
      }
      for (var i = 0; i < enc.cipherText.length; i++) {
        final bad = EncryptedItem(
          nonce: enc.nonce,
          cipherText: flipBit(enc.cipherText, i),
        );
        expect(
          () => cipher.decrypt(item: bad, itemId: itemId, vaultKey: vaultKey),
          throwsDecryptionFailed(),
          reason: 'ciphertext byte $i',
        );
      }
    });

    test('truncated or extended ciphertext fails', () {
      final enc = cipher.encrypt(
        json: sample,
        itemId: itemId,
        vaultKey: vaultKey,
      );
      final truncated = EncryptedItem(
        nonce: enc.nonce,
        cipherText: enc.cipherText.sublist(0, enc.cipherText.length - 1),
      );
      final extended = EncryptedItem(
        nonce: enc.nonce,
        cipherText: Uint8List.fromList([...enc.cipherText, 0]),
      );
      for (final bad in [truncated, extended]) {
        expect(
          () => cipher.decrypt(item: bad, itemId: itemId, vaultKey: vaultKey),
          throwsDecryptionFailed(),
        );
      }
    });

    test('ciphertext moved to another item id fails', () {
      final enc = cipher.encrypt(
        json: sample,
        itemId: itemId,
        vaultKey: vaultKey,
      );
      expect(
        () =>
            cipher.decrypt(item: enc, itemId: 'item-0002', vaultKey: vaultKey),
        throwsDecryptionFailed(),
      );
    });

    test('rejects empty item id and wrong key size', () {
      expect(
        () => cipher.encrypt(json: sample, itemId: '', vaultKey: vaultKey),
        throwsArgumentError,
      );
      expect(
        () => cipher.encrypt(
          json: sample,
          itemId: itemId,
          vaultKey: sodium.secureRandom(16),
        ),
        throwsArgumentError,
      );
    });

    test('authentic but non-object JSON is rejected', () {
      // Simulate a validly-encrypted payload that isn't a JSON object.
      final aead = sodium.crypto.aeadXChaCha20Poly1305IETF;
      final nonce = sodium.randombytes.buf(aead.nonceBytes);
      final ct = aead.encrypt(
        message: utf8.encode('[1,2,3]'),
        nonce: nonce,
        key: vaultKey,
        additionalData: utf8.encode('arken/item/v1/$itemId'),
      );
      expect(
        () => cipher.decrypt(
          item: EncryptedItem(nonce: nonce, cipherText: ct),
          itemId: itemId,
          vaultKey: vaultKey,
        ),
        throwsA(isA<CryptoFormatException>()),
      );
    });
  });

  group('EncryptedItem serialization', () {
    test('bytes round-trip and still decrypt', () {
      final enc = cipher.encrypt(
        json: sample,
        itemId: itemId,
        vaultKey: vaultKey,
      );
      final bytes = enc.toBytes();
      expect(bytes[0], EncryptedItem.formatVersion);
      final restored = EncryptedItem.fromBytes(bytes);
      expect(
        cipher.decrypt(item: restored, itemId: itemId, vaultKey: vaultKey),
        sample,
      );
    });

    test('rejects unknown version and short input', () {
      final bytes = cipher
          .encrypt(json: sample, itemId: itemId, vaultKey: vaultKey)
          .toBytes();
      expect(
        () =>
            EncryptedItem.fromBytes(Uint8List.fromList([9, ...bytes.skip(1)])),
        throwsA(isA<CryptoFormatException>()),
      );
      expect(
        () => EncryptedItem.fromBytes(bytes.sublist(0, 20)),
        throwsA(isA<CryptoFormatException>()),
      );
    });
  });
}
