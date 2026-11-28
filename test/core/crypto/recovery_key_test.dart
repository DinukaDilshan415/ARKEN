import 'package:arken/core/crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sodium/sodium_sumo.dart';

import 'test_helpers.dart';

void main() {
  late SodiumSumo sodium;

  setUpAll(() async => sodium = await initSodium());

  final format = RegExp(r'^([0-9A-HJKMNP-TV-Z]{4}-){12}[0-9A-HJKMNP-TV-Z]{4}$');

  group('RecoveryKey', () {
    test('generates 32 random bytes', () {
      final a = RecoveryKey.generate(sodium);
      final b = RecoveryKey.generate(sodium);
      expect(a.key.length, 32);
      expect(keyBytes(a.key), isNot(keyBytes(b.key)));
    });

    test('display string is 13 dash-separated groups of Crockford Base32', () {
      for (var i = 0; i < 50; i++) {
        final display = RecoveryKey.generate(sodium).toDisplayString();
        expect(display, matches(format));
      }
    });

    test('display string round-trips to the same key bytes', () {
      for (var i = 0; i < 50; i++) {
        final key = RecoveryKey.generate(sodium);
        final parsed = RecoveryKey.parse(sodium, key.toDisplayString());
        expect(keyBytes(parsed.key), keyBytes(key.key));
      }
    });

    test('encodes known bytes correctly', () {
      final zeros = RecoveryKey.parse(sodium, '0' * 52);
      expect(keyBytes(zeros.key), List.filled(32, 0));
      expect(zeros.toDisplayString(), List.filled(13, '0000').join('-'));

      // 0xFF * 32 = 256 one-bits: 51 'Z' then 1 one-bit + 4 zero padding = 'G'.
      final ones = RecoveryKey.parse(sodium, '${'Z' * 51}G');
      expect(keyBytes(ones.key), List.filled(32, 0xFF));
    });

    test('parse is lenient about case, dashes, whitespace and aliases', () {
      final key = RecoveryKey.generate(sodium);
      final display = key.toDisplayString();
      final expected = keyBytes(key.key);

      final variants = [
        display.toLowerCase(),
        display.replaceAll('-', ''),
        display.replaceAll('-', ' '),
        '  ${display.replaceAll('-', '\n')}  ',
        display.replaceAll('0', 'O').replaceAll('1', 'l'),
        display.replaceAll('1', 'I'),
      ];
      for (final v in variants) {
        expect(keyBytes(RecoveryKey.parse(sodium, v).key), expected, reason: v);
      }
    });

    test('rejects wrong length', () {
      final display = RecoveryKey.generate(sodium).toDisplayString();
      for (final bad in ['', display.substring(1), '${display}0']) {
        expect(
          () => RecoveryKey.parse(sodium, bad),
          throwsA(isA<CryptoFormatException>()),
        );
      }
    });

    test('rejects characters outside the alphabet', () {
      for (final bad in ['U', '*', 'é', '#']) {
        expect(
          () => RecoveryKey.parse(sodium, '$bad${'0' * 51}'),
          throwsA(isA<CryptoFormatException>()),
          reason: bad,
        );
      }
    });

    test('rejects non-zero padding bits', () {
      // Last char must only use its top bit ('0' or 'G').
      expect(
        () => RecoveryKey.parse(sodium, '${'0' * 51}1'),
        throwsA(isA<CryptoFormatException>()),
      );
    });
  });
}
