import 'dart:typed_data';

import 'package:sodium/sodium_sumo.dart';

import 'crypto_exceptions.dart';

/// A 256-bit random recovery key, shown to the user as Crockford Base32 in
/// groups of four, e.g. `7KQ4-M2XP-...` (13 groups).
///
/// The raw 32 bytes come from libsodium's CSPRNG and are used directly as an
/// XChaCha20-Poly1305 wrapping key (they are uniformly random, so no KDF is
/// needed). Base32 here is only a display encoding, not cryptography.
class RecoveryKey {
  RecoveryKey._(this.key);

  /// Raw key bytes. Owned by this object; released by [dispose].
  final SecureKey key;

  static const keyBytes = 32;
  static const groupLength = 4;

  /// 256 bits / 5 bits per char, rounded up.
  static const charCount = 52;

  // Crockford Base32: no I, L, O, U.
  static const _alphabet = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';

  /// Generates a new random recovery key.
  factory RecoveryKey.generate(Sodium sodium) =>
      RecoveryKey._(sodium.secureRandom(keyBytes));

  /// Parses user input. Case-insensitive; ignores dashes and whitespace and
  /// accepts Crockford aliases (O→0, I/L→1).
  ///
  /// Throws [CryptoFormatException] if the input is not a valid key. A
  /// well-formed but *wrong* key is only detected when unwrapping.
  factory RecoveryKey.parse(Sodium sodium, String input) {
    final chars = input
        .toUpperCase()
        .replaceAll(RegExp(r'[\s-]'), '')
        .replaceAll('O', '0')
        .replaceAll(RegExp('[IL]'), '1');
    if (chars.length != charCount) {
      throw const CryptoFormatException('Recovery key has the wrong length');
    }

    final bytes = Uint8List(keyBytes);
    try {
      var buffer = 0;
      var bits = 0;
      var index = 0;
      for (final unit in chars.codeUnits) {
        final value = _alphabet.indexOf(String.fromCharCode(unit));
        if (value < 0) {
          throw const CryptoFormatException(
            'Recovery key contains invalid characters',
          );
        }
        buffer = (buffer << 5) | value;
        bits += 5;
        if (bits >= 8) {
          bits -= 8;
          if (index < keyBytes) bytes[index++] = (buffer >> bits) & 0xFF;
          buffer &= (1 << bits) - 1;
        }
      }
      // 52 chars = 260 bits; the 4 trailing padding bits must be zero.
      if (buffer != 0) {
        throw const CryptoFormatException('Recovery key is not valid');
      }
      return RecoveryKey._(sodium.secureCopy(bytes));
    } finally {
      bytes.fillRange(0, bytes.length, 0);
    }
  }

  /// Human-readable form, e.g. `7KQ4-M2XP-...`. This string is a secret:
  /// show it once, never log or persist it.
  String toDisplayString() {
    return key.runUnlockedSync((bytes) {
      final out = StringBuffer();
      var buffer = 0;
      var bits = 0;
      var written = 0;
      void emit(int value) {
        if (written > 0 && written % groupLength == 0) out.write('-');
        out.write(_alphabet[value]);
        written++;
      }

      for (final byte in bytes) {
        buffer = (buffer << 8) | byte;
        bits += 8;
        while (bits >= 5) {
          bits -= 5;
          emit((buffer >> bits) & 0x1F);
        }
        buffer &= (1 << bits) - 1;
      }
      if (bits > 0) emit((buffer << (5 - bits)) & 0x1F);
      return out.toString();
    });
  }

  void dispose() => key.dispose();
}
