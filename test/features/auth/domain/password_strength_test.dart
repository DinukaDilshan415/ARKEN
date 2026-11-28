import 'package:arken/features/auth/domain/password_strength.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('estimatePasswordStrength', () {
    test('empty is none', () {
      expect(estimatePasswordStrength(''), PasswordStrength.none);
    });

    test('short or trivial passwords are weak', () {
      for (final pw in [
        'a',
        'abc',
        'hunter2',
        'password',
        'aaaaaaaaaaaa',
        'abcdefghijkl',
        '123456789012',
        'Password123!',
        'qwertyqwerty',
      ]) {
        expect(estimatePasswordStrength(pw), PasswordStrength.weak, reason: pw);
      }
    });

    test('long random-looking passwords are very strong', () {
      for (final pw in [
        'T7#qL9!vR2@xM4\$z',
        'coffee at 7am, always! (no sugar)',
      ]) {
        expect(
          estimatePasswordStrength(pw),
          PasswordStrength.veryStrong,
          reason: pw,
        );
      }
    });

    test('long passphrases rate at least strong', () {
      expect(
        estimatePasswordStrength('correct horse battery staple').index,
        greaterThanOrEqualTo(PasswordStrength.strong.index),
      );
    });

    test('mid-length mixed passwords land in between', () {
      final s = estimatePasswordStrength('Blue-Kite-42');
      expect(s, isIn([PasswordStrength.fair, PasswordStrength.strong]));
    });

    test('strength grows with length', () {
      var previous = PasswordStrength.none;
      for (final pw in ['k', 'k7#', 'k7#Lq9', 'k7#Lq9!vR2', 'k7#Lq9!vR2@xM4']) {
        final s = estimatePasswordStrength(pw);
        expect(s.index, greaterThanOrEqualTo(previous.index), reason: pw);
        previous = s;
      }
    });

    test('non-ASCII characters count', () {
      expect(
        estimatePasswordStrength('මගේ රහස් වචනය 2026!').index,
        greaterThanOrEqualTo(PasswordStrength.strong.index),
      );
    });
  });

  group('PasswordRequirements', () {
    test('all met for a good, matching password', () {
      const pw = 'Coffee at 7am, always!';
      final r = PasswordRequirements.check(pw, pw);
      expect(r.longEnough, isTrue);
      expect(r.hasNumbersAndSymbols, isTrue);
      expect(r.matches, isTrue);
      expect(r.isAcceptable, isTrue);
    });

    test('rejects shorter than 12 characters', () {
      const pw = 'Xy7!pQ2#zR9';
      final r = PasswordRequirements.check(pw, pw);
      expect(r.longEnough, isFalse);
      expect(r.isAcceptable, isFalse);
    });

    test('rejects mismatched confirmation', () {
      final r = PasswordRequirements.check(
        'Coffee at 7am, always!',
        'Coffee at 7am, always',
      );
      expect(r.matches, isFalse);
      expect(r.isAcceptable, isFalse);
    });

    test('empty password never "matches"', () {
      expect(PasswordRequirements.check('', '').matches, isFalse);
    });

    test('rejects long but weak passwords', () {
      const pw = 'passwordpassword';
      final r = PasswordRequirements.check(pw, pw);
      expect(r.longEnough, isTrue);
      expect(r.isAcceptable, isFalse);
    });

    test('numbers and symbols are recommended, not required', () {
      const pw = 'correct horse battery staple';
      final r = PasswordRequirements.check(pw, pw);
      expect(r.hasNumbersAndSymbols, isFalse);
      expect(r.isAcceptable, isTrue);
    });
  });
}
