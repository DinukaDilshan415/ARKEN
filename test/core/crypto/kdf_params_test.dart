import 'package:arken/core/crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('KdfParams', () {
    test('presets match libsodium argon2id constants', () {
      expect(KdfParams.interactive.opsLimit, 2);
      expect(KdfParams.interactive.memLimit, 67108864);
      expect(KdfParams.moderate.opsLimit, 3);
      expect(KdfParams.moderate.memLimit, 268435456);
      expect(KdfParams.sensitive.opsLimit, 4);
      expect(KdfParams.sensitive.memLimit, 1073741824);
      expect(KdfParams.defaults, KdfParams.moderate);
    });

    test('JSON round-trip', () {
      for (final p in [
        KdfParams.interactive,
        KdfParams.moderate,
        KdfParams.sensitive,
        const KdfParams(opsLimit: 5, memLimit: 128 * 1024 * 1024),
      ]) {
        expect(KdfParams.fromJson(p.toJson()), p);
      }
      expect(KdfParams.moderate.toJson()['alg'], 'argon2id13');
    });

    test('rejects other algorithms', () {
      final json = KdfParams.moderate.toJson()..['alg'] = 'argon2i13';
      expect(
        () => KdfParams.fromJson(json),
        throwsA(isA<CryptoFormatException>()),
      );
    });

    test('rejects missing or non-int fields', () {
      expect(
        () => KdfParams.fromJson({'alg': 'argon2id13', 'ops': 3}),
        throwsA(isA<CryptoFormatException>()),
      );
      expect(
        () => KdfParams.fromJson({'alg': 'argon2id13', 'ops': '3', 'mem': 1}),
        throwsA(isA<CryptoFormatException>()),
      );
    });

    test('rejects params weaker than interactive (downgrade)', () {
      final weakOps = {'alg': 'argon2id13', 'ops': 1, 'mem': 268435456};
      final weakMem = {'alg': 'argon2id13', 'ops': 3, 'mem': 8 * 1024 * 1024};
      expect(
        () => KdfParams.fromJson(weakOps),
        throwsA(isA<CryptoFormatException>()),
      );
      expect(
        () => KdfParams.fromJson(weakMem),
        throwsA(isA<CryptoFormatException>()),
      );
      expect(
        () => const KdfParams(opsLimit: 1, memLimit: 67108864).validate(),
        throwsArgumentError,
      );
    });
  });
}
