import 'package:arken/core/crypto/crypto.dart';
import 'package:arken/features/auth/domain/password_strength.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sodium/sodium_sumo.dart';

import 'test_helpers.dart';

void main() {
  late SodiumSumo sodium;
  late PasswordGenerator generator;

  setUpAll(() async {
    sodium = await initSodium();
    generator = PasswordGenerator(sodium);
  });

  bool containsAny(String s, String pool) => s.split('').any(pool.contains);

  test('defaults to 16 characters', () {
    expect(generator.generate(), hasLength(16));
  });

  test('respects length bounds', () {
    expect(generator.generate(length: 8), hasLength(8));
    expect(generator.generate(length: 128), hasLength(128));
    expect(() => generator.generate(length: 7), throwsRangeError);
    expect(() => generator.generate(length: 129), throwsRangeError);
  });

  test('always contains every enabled class', () {
    for (var i = 0; i < 300; i++) {
      final p = generator.generate(length: 8);
      expect(containsAny(p, PasswordGenerator.lowercase), isTrue, reason: p);
      expect(containsAny(p, PasswordGenerator.uppercase), isTrue, reason: p);
      expect(containsAny(p, PasswordGenerator.digits), isTrue, reason: p);
      expect(containsAny(p, PasswordGenerator.symbols), isTrue, reason: p);
    }
  });

  test('omits disabled classes', () {
    for (var i = 0; i < 100; i++) {
      final p = generator.generate(
        useUppercase: false,
        useDigits: false,
        useSymbols: false,
      );
      expect(p, matches(RegExp(r'^[a-z]+$')));
    }
  });

  test('never uses ambiguous characters', () {
    final all = List.generate(200, (_) => generator.generate()).join();
    for (final c in ['l', 'I', 'O', '0', '1']) {
      expect(all.contains(c), isFalse, reason: c);
    }
  });

  test('outputs are unique', () {
    final set = {for (var i = 0; i < 1000; i++) generator.generate()};
    expect(set, hasLength(1000));
  });

  test('characters are roughly uniform (no gross bias)', () {
    const pool =
        PasswordGenerator.lowercase +
        PasswordGenerator.uppercase +
        PasswordGenerator.digits +
        PasswordGenerator.symbols;
    final counts = <String, int>{};
    const samples = 2000;
    for (var i = 0; i < samples; i++) {
      for (final c in generator.generate(length: 64).split('')) {
        counts[c] = (counts[c] ?? 0) + 1;
      }
    }
    expect(counts.keys.toSet(), pool.split('').toSet());
    final expected = samples * 64 / pool.length;
    for (final MapEntry(:key, :value) in counts.entries) {
      // Guaranteed-class picks skew small pools slightly; allow ±25%.
      expect(
        value,
        inInclusiveRange(expected * 0.75, expected * 1.4),
        reason: key,
      );
    }
  });

  test('default passwords rate "very strong" on the strength meter', () {
    for (var i = 0; i < 50; i++) {
      final p = generator.generate();
      expect(
        estimatePasswordStrength(p),
        PasswordStrength.veryStrong,
        reason: p,
      );
    }
  });
}
