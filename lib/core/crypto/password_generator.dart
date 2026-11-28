import 'package:sodium/sodium.dart';

/// Random password generator built on libsodium's `randombytes_uniform`
/// (unbiased, CSPRNG-backed). Ambiguous characters (l, I, O, 0, 1) are left
/// out so generated passwords are easy to read and type.
class PasswordGenerator {
  PasswordGenerator(this._sodium);

  final Sodium _sodium;

  static const lowercase = 'abcdefghijkmnopqrstuvwxyz';
  static const uppercase = 'ABCDEFGHJKLMNPQRSTUVWXYZ';
  static const digits = '23456789';
  static const symbols = r'!@#$%^&*-_=+?';

  static const defaultLength = 16;
  static const minLength = 8;
  static const maxLength = 128;

  /// Generates a password of [length] containing at least one character
  /// from every enabled class.
  String generate({
    int length = defaultLength,
    bool useUppercase = true,
    bool useDigits = true,
    bool useSymbols = true,
  }) {
    if (length < minLength || length > maxLength) {
      throw RangeError.range(length, minLength, maxLength, 'length');
    }
    final classes = [
      lowercase,
      if (useUppercase) uppercase,
      if (useDigits) digits,
      if (useSymbols) symbols,
    ];
    final all = classes.join();

    final chars = <String>[
      for (final c in classes) _pick(c),
      for (var i = classes.length; i < length; i++) _pick(all),
    ];

    // Fisher–Yates so the guaranteed characters aren't always first.
    for (var i = chars.length - 1; i > 0; i--) {
      final j = _sodium.randombytes.uniform(i + 1);
      final tmp = chars[i];
      chars[i] = chars[j];
      chars[j] = tmp;
    }
    return chars.join();
  }

  String _pick(String pool) => pool[_sodium.randombytes.uniform(pool.length)];
}
