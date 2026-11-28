import 'dart:convert';
import 'dart:typed_data';

import 'package:arken/core/crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sodium/sodium_sumo.dart';

import 'test_helpers.dart';

void main() {
  late SodiumSumo sodium;
  late AttachmentCipher cipher;

  setUpAll(() async {
    sodium = await initSodium();
    cipher = AttachmentCipher(sodium);
  });

  Uint8List random(int n) => sodium.randombytes.buf(n);

  /// Splits [bytes] into uneven pieces, like a real file stream.
  Stream<List<int>> streamOf(Uint8List bytes, {int piece = 7000}) async* {
    for (var i = 0; i < bytes.length; i += piece) {
      yield bytes.sublist(i, (i + piece).clamp(0, bytes.length));
    }
  }

  Future<Uint8List> encrypt(Uint8List plain, SecureKey key) async {
    final out = BytesBuilder();
    await for (final c in cipher.encrypt(streamOf(plain), key)) {
      out.add(c);
    }
    return out.takeBytes();
  }

  Future<Uint8List> decrypt(Uint8List file, SecureKey key) =>
      cipher.decrypt(streamOf(file, piece: 5000), key);

  const chunk = AttachmentCipher.chunkSize;

  group('round-trip', () {
    for (final size in [
      0,
      1,
      100,
      chunk - 1,
      chunk,
      chunk + 1,
      3 * chunk,
      3 * chunk + 12345,
    ]) {
      test('$size bytes', () async {
        final key = cipher.generateFileKey();
        final plain = random(size);
        final file = await encrypt(plain, key);
        expect(await decrypt(file, key), plain);
      });
    }

    test('file starts with the ARKA prefix and is chunked', () async {
      final key = cipher.generateFileKey();
      final file = await encrypt(random(2 * chunk + 10), key);
      expect(ascii.decode(file.sublist(0, 4)), 'ARKA');
      expect(file[4], AttachmentCipher.formatVersion);
      // prefix + header + 3 chunks, each with a 17-byte tag.
      expect(
        file.length,
        AttachmentCipher.prefixLength +
            sodium.crypto.secretStream.headerBytes +
            (2 * chunk + 10) +
            3 * sodium.crypto.secretStream.aBytes,
      );
    });

    test('ciphertext does not contain the plaintext', () async {
      final key = cipher.generateFileKey();
      final plain = Uint8List.fromList(
        utf8.encode('%PDF-1.7 passport number N1234567 ' * 200),
      );
      final file = await encrypt(plain, key);
      expect(latin1.decode(file), isNot(contains('N1234567')));
      expect(latin1.decode(file), isNot(contains('%PDF')));
    });

    test('same file and key encrypt differently each time', () async {
      final key = cipher.generateFileKey();
      final plain = random(1000);
      expect(await encrypt(plain, key), isNot(await encrypt(plain, key)));
    });
  });

  group('failures', () {
    late SecureKey key;
    late Uint8List plain;
    late Uint8List file;

    setUp(() async {
      key = cipher.generateFileKey();
      plain = random(2 * chunk + 500);
      file = await encrypt(plain, key);
    });

    final failsAuth = throwsA(isA<DecryptionFailedException>());

    test('wrong key', () async {
      await expectLater(decrypt(file, cipher.generateFileKey()), failsAuth);
    });

    test('a flipped bit anywhere after the prefix', () async {
      final positions = [
        AttachmentCipher.prefixLength, // header
        AttachmentCipher.prefixLength + 30, // first chunk
        file.length ~/ 2, // middle chunk
        file.length - 1, // final tag
      ];
      for (final i in positions) {
        await expectLater(
          decrypt(flipBit(file, i), key),
          failsAuth,
          reason: '$i',
        );
      }
    });

    test('truncation: last chunk dropped', () async {
      final cut = file.sublist(0, file.length - (500 + 17));
      await expectLater(decrypt(cut, key), failsAuth);
    });

    test('truncation: a few bytes dropped', () async {
      await expectLater(
        decrypt(file.sublist(0, file.length - 3), key),
        failsAuth,
      );
    });

    test('chunks swapped', () async {
      final start =
          AttachmentCipher.prefixLength +
          sodium.crypto.secretStream.headerBytes;
      const c = chunk + 17;
      final swapped = Uint8List.fromList([
        ...file.sublist(0, start),
        ...file.sublist(start + c, start + 2 * c),
        ...file.sublist(start, start + c),
        ...file.sublist(start + 2 * c),
      ]);
      await expectLater(decrypt(swapped, key), failsAuth);
    });

    test('extra data appended', () async {
      await expectLater(
        decrypt(Uint8List.fromList([...file, 1, 2, 3]), key),
        failsAuth,
      );
    });

    test('wrong magic or version is a format error', () async {
      final notOurs = Uint8List.fromList(file)..[0] = 0x58;
      await expectLater(
        decrypt(notOurs, key),
        throwsA(isA<CryptoFormatException>()),
      );
      final future = Uint8List.fromList(file)..[4] = 9;
      await expectLater(
        decrypt(future, key),
        throwsA(isA<CryptoFormatException>()),
      );
      await expectLater(
        decrypt(Uint8List.fromList([0x41, 0x52]), key),
        throwsA(isA<CryptoFormatException>()),
      );
    });
  });

  group('size limit', () {
    test('rejects input over maxBytes', () async {
      final key = cipher.generateFileKey();
      final stream = cipher.encrypt(streamOf(random(1000)), key, maxBytes: 999);
      await expectLater(
        stream.drain<void>(),
        throwsA(isA<AttachmentTooLargeException>()),
      );
    });

    test('accepts input exactly at maxBytes and reports progress', () async {
      final key = cipher.generateFileKey();
      final seen = <int>[];
      await cipher
          .encrypt(
            streamOf(random(1000), piece: 400),
            key,
            maxBytes: 1000,
            onProgress: seen.add,
          )
          .drain<void>();
      expect(seen, [400, 800, 1000]);
    });
  });

  group('file key wrapping', () {
    test('round-trip', () {
      final vaultKey = sodium.secureRandom(32);
      final fileKey = cipher.generateFileKey();
      final wrapped = cipher.wrapFileKey(
        fileKey: fileKey,
        vaultKey: vaultKey,
        attachmentId: 'a1',
      );
      final back = cipher.unwrapFileKey(
        wrapped: wrapped,
        vaultKey: vaultKey,
        attachmentId: 'a1',
      );
      expect(keyBytes(back), keyBytes(fileKey));
      expect(wrapped.cipherText.sublist(0, 32), isNot(keyBytes(fileKey)));
    });

    test('each file gets a different key', () {
      expect(
        keyBytes(cipher.generateFileKey()),
        isNot(keyBytes(cipher.generateFileKey())),
      );
    });

    test('wrong vault key, other attachment id, or tampering fail', () {
      final vaultKey = sodium.secureRandom(32);
      final wrapped = cipher.wrapFileKey(
        fileKey: cipher.generateFileKey(),
        vaultKey: vaultKey,
        attachmentId: 'a1',
      );
      final failsAuth = throwsA(isA<DecryptionFailedException>());
      expect(
        () => cipher.unwrapFileKey(
          wrapped: wrapped,
          vaultKey: sodium.secureRandom(32),
          attachmentId: 'a1',
        ),
        failsAuth,
      );
      expect(
        () => cipher.unwrapFileKey(
          wrapped: wrapped,
          vaultKey: vaultKey,
          attachmentId: 'a2',
        ),
        failsAuth,
      );
      expect(
        () => cipher.unwrapFileKey(
          wrapped: WrappedKey(
            nonce: wrapped.nonce,
            cipherText: flipBit(wrapped.cipherText, 3),
          ),
          vaultKey: vaultKey,
          attachmentId: 'a1',
        ),
        failsAuth,
      );
    });

    test('item and attachment-meta contexts do not mix', () {
      final vaultKey = sodium.secureRandom(32);
      final items = ItemCipher(sodium);
      final meta = ItemCipher(
        sodium,
        context: ItemCipher.attachmentMetaContext,
      );
      final enc = meta.encrypt(
        json: {'name': 'scan.pdf'},
        itemId: 'x',
        vaultKey: vaultKey,
      );
      expect(meta.decrypt(item: enc, itemId: 'x', vaultKey: vaultKey), {
        'name': 'scan.pdf',
      });
      expect(
        () => items.decrypt(item: enc, itemId: 'x', vaultKey: vaultKey),
        throwsA(isA<DecryptionFailedException>()),
      );
    });
  });
}
