import 'dart:convert';
import 'dart:typed_data';

import 'package:sodium/sodium_sumo.dart';

import 'crypto_exceptions.dart';
import 'encrypted_item.dart';

/// Encrypts vault items (JSON objects) with the vault key using libsodium
/// `crypto_aead_xchacha20poly1305_ietf` and a fresh random nonce each time.
///
/// The item id is bound as associated data, so a ciphertext moved to a
/// different item (e.g. by editing the database) fails to decrypt.
class ItemCipher {
  /// [context] namespaces the associated data so ciphertexts from different
  /// uses (items, attachment metadata) can never be swapped for each other.
  ItemCipher(this._sodium, {this.context = itemContext});

  final Sodium _sodium;
  final String context;

  static const itemContext = 'arken/item/v1';
  static const attachmentMetaContext = 'arken/attachment-meta/v1';

  /// Previous item versions (bound to the history entry's id).
  static const historyContext = 'arken/item-history/v1';

  /// The list of changed field labels stored with a history entry.
  static const historyChangesContext = 'arken/item-history-changes/v1';

  /// The same cipher for another [context] (same libsodium instance).
  ItemCipher forContext(String context) =>
      ItemCipher(_sodium, context: context);

  Aead get _aead => _sodium.crypto.aeadXChaCha20Poly1305IETF;

  EncryptedItem encrypt({
    required Map<String, Object?> json,
    required String itemId,
    required SecureKey vaultKey,
  }) {
    _checkArgs(itemId, vaultKey);
    final plain = utf8.encode(jsonEncode(json));
    try {
      final nonce = _sodium.randombytes.buf(_aead.nonceBytes);
      final cipherText = _aead.encrypt(
        message: plain,
        nonce: nonce,
        key: vaultKey,
        additionalData: _associatedData(itemId),
      );
      return EncryptedItem(nonce: nonce, cipherText: cipherText);
    } finally {
      plain.fillRange(0, plain.length, 0);
    }
  }

  /// Throws [DecryptionFailedException] if the key is wrong, the data was
  /// tampered with, or [itemId] doesn't match the one used to encrypt.
  Map<String, Object?> decrypt({
    required EncryptedItem item,
    required String itemId,
    required SecureKey vaultKey,
  }) {
    _checkArgs(itemId, vaultKey);
    if (item.nonce.length != _aead.nonceBytes ||
        item.cipherText.length < _aead.aBytes) {
      throw const CryptoFormatException('Encrypted item has invalid length');
    }
    final Uint8List plain;
    try {
      plain = _aead.decrypt(
        cipherText: item.cipherText,
        nonce: item.nonce,
        key: vaultKey,
        additionalData: _associatedData(itemId),
      );
    } on SodiumException {
      throw const DecryptionFailedException();
    }
    try {
      final decoded = jsonDecode(utf8.decode(plain));
      if (decoded is! Map<String, Object?>) {
        throw const CryptoFormatException('Item is not a JSON object');
      }
      return decoded;
    } on FormatException {
      throw const CryptoFormatException('Item is not valid JSON');
    } finally {
      plain.fillRange(0, plain.length, 0);
    }
  }

  Uint8List _associatedData(String itemId) => utf8.encode('$context/$itemId');

  void _checkArgs(String itemId, SecureKey vaultKey) {
    if (itemId.isEmpty) {
      throw ArgumentError.value(itemId, 'itemId', 'must not be empty');
    }
    if (vaultKey.length != _aead.keyBytes) {
      throw ArgumentError.value(vaultKey.length, 'vaultKey.length');
    }
  }
}
