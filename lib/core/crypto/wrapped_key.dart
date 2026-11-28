import 'dart:typed_data';

import 'package:meta/meta.dart';

import 'crypto_exceptions.dart';

/// A key encrypted ("wrapped") under another key with
/// XChaCha20-Poly1305-IETF.
///
/// Binary layout: `version (1) | nonce (24) | ciphertext + tag`.
@immutable
class WrappedKey {
  const WrappedKey({required this.nonce, required this.cipherText});

  static const formatVersion = 1;
  static const nonceBytes = 24;
  static const _tagBytes = 16;

  final Uint8List nonce;

  /// Encrypted key followed by the 16-byte Poly1305 tag.
  final Uint8List cipherText;

  Uint8List toBytes() {
    final out = Uint8List(1 + nonce.length + cipherText.length);
    out[0] = formatVersion;
    out.setRange(1, 1 + nonce.length, nonce);
    out.setRange(1 + nonce.length, out.length, cipherText);
    return out;
  }

  /// Throws [CryptoFormatException] on unknown version or bad length.
  factory WrappedKey.fromBytes(Uint8List bytes) {
    if (bytes.length < 1 + nonceBytes + _tagBytes + 1) {
      throw const CryptoFormatException('Wrapped key too short');
    }
    if (bytes[0] != formatVersion) {
      throw const CryptoFormatException('Unsupported wrapped key version');
    }
    return WrappedKey(
      nonce: Uint8List.fromList(bytes.sublist(1, 1 + nonceBytes)),
      cipherText: Uint8List.fromList(bytes.sublist(1 + nonceBytes)),
    );
  }
}
