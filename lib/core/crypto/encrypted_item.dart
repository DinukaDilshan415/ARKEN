import 'dart:typed_data';

import 'package:meta/meta.dart';

import 'crypto_exceptions.dart';

/// A vault item encrypted with XChaCha20-Poly1305-IETF.
///
/// Binary layout: `version (1) | nonce (24) | ciphertext + tag`.
@immutable
class EncryptedItem {
  const EncryptedItem({required this.nonce, required this.cipherText});

  static const formatVersion = 1;
  static const nonceBytes = 24;
  static const _tagBytes = 16;

  final Uint8List nonce;

  /// Encrypted UTF-8 JSON followed by the 16-byte Poly1305 tag.
  final Uint8List cipherText;

  Uint8List toBytes() {
    final out = Uint8List(1 + nonce.length + cipherText.length);
    out[0] = formatVersion;
    out.setRange(1, 1 + nonce.length, nonce);
    out.setRange(1 + nonce.length, out.length, cipherText);
    return out;
  }

  /// Throws [CryptoFormatException] on unknown version or bad length.
  factory EncryptedItem.fromBytes(Uint8List bytes) {
    if (bytes.length < 1 + nonceBytes + _tagBytes) {
      throw const CryptoFormatException('Encrypted item too short');
    }
    if (bytes[0] != formatVersion) {
      throw const CryptoFormatException('Unsupported encrypted item version');
    }
    return EncryptedItem(
      nonce: Uint8List.fromList(bytes.sublist(1, 1 + nonceBytes)),
      cipherText: Uint8List.fromList(bytes.sublist(1 + nonceBytes)),
    );
  }
}
