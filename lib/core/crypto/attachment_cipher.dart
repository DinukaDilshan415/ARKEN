import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:sodium/sodium.dart';

import 'crypto_exceptions.dart';
import 'wrapped_key.dart';

/// The plaintext exceeded the allowed attachment size.
class AttachmentTooLargeException implements Exception {
  const AttachmentTooLargeException(this.maxBytes);
  final int maxBytes;

  @override
  String toString() => 'AttachmentTooLargeException(max $maxBytes bytes)';
}

/// Encrypts attachment files, each under its own random key, with
/// libsodium `crypto_secretstream_xchacha20poly1305` in fixed-size chunks
/// (sodium's `pushChunked`/`pullChunked`). The last chunk carries the FINAL
/// tag, so truncation, reordering and tampering are all detected.
///
/// File layout: `"ARKA" | version (1) | secretstream header | chunks…`.
///
/// The per-file key is wrapped with the vault key using
/// `crypto_aead_xchacha20poly1305_ietf`, with the attachment id as
/// associated data.
class AttachmentCipher {
  AttachmentCipher(this._sodium);

  final Sodium _sodium;

  /// Plaintext bytes per secretstream chunk.
  static const chunkSize = 64 * 1024;
  static const formatVersion = 1;
  static final _magic = ascii.encode('ARKA');
  static int get prefixLength => _magic.length + 1;

  SecretStream get _stream => _sodium.crypto.secretStream;
  Aead get _aead => _sodium.crypto.aeadXChaCha20Poly1305IETF;

  /// New random key for one file. The caller must dispose it.
  SecureKey generateFileKey() => _stream.keygen();

  WrappedKey wrapFileKey({
    required SecureKey fileKey,
    required SecureKey vaultKey,
    required String attachmentId,
  }) {
    final nonce = _sodium.randombytes.buf(_aead.nonceBytes);
    final cipherText = fileKey.runUnlockedSync(
      (plain) => _aead.encrypt(
        message: plain,
        nonce: nonce,
        key: vaultKey,
        additionalData: _keyAd(attachmentId),
      ),
    );
    return WrappedKey(nonce: nonce, cipherText: cipherText);
  }

  /// Throws [DecryptionFailedException] for a wrong vault key, a different
  /// attachment id, or a tampered blob.
  SecureKey unwrapFileKey({
    required WrappedKey wrapped,
    required SecureKey vaultKey,
    required String attachmentId,
  }) {
    final Uint8List plain;
    try {
      plain = _aead.decrypt(
        cipherText: wrapped.cipherText,
        nonce: wrapped.nonce,
        key: vaultKey,
        additionalData: _keyAd(attachmentId),
      );
    } on SodiumException {
      throw const DecryptionFailedException();
    }
    try {
      if (plain.length != _stream.keyBytes) {
        throw const CryptoFormatException('Wrapped file key has wrong size');
      }
      return _sodium.secureCopy(plain);
    } finally {
      plain.fillRange(0, plain.length, 0);
    }
  }

  /// Encrypts [plaintext] into the attachment file format. Errors with
  /// [AttachmentTooLargeException] once more than [maxBytes] are read.
  /// [onProgress] receives the plaintext byte count so far.
  Stream<List<int>> encrypt(
    Stream<List<int>> plaintext,
    SecureKey fileKey, {
    int? maxBytes,
    void Function(int bytesRead)? onProgress,
  }) async* {
    yield [..._magic, formatVersion];
    var total = 0;
    final counted = plaintext.map((chunk) {
      total += chunk.length;
      if (maxBytes != null && total > maxBytes) {
        throw AttachmentTooLargeException(maxBytes);
      }
      onProgress?.call(total);
      return chunk;
    });
    yield* _stream.pushChunked(
      messageStream: counted,
      key: fileKey,
      chunkSize: chunkSize,
    );
  }

  /// Decrypts a whole attachment file into memory. Throws
  /// [DecryptionFailedException] if the key is wrong or the file was
  /// tampered with or truncated; [CryptoFormatException] for a file that
  /// isn't an attachment at all.
  Future<Uint8List> decrypt(
    Stream<List<int>> cipherText,
    SecureKey fileKey,
  ) async {
    final out = BytesBuilder();
    try {
      final plain = _stream.pullChunked(
        cipherStream: _stripPrefix(cipherText),
        key: fileKey,
        chunkSize: chunkSize,
      );
      await for (final chunk in plain) {
        out.add(chunk);
        if (chunk is Uint8List) chunk.fillRange(0, chunk.length, 0);
      }
      return out.takeBytes();
    } on CryptoFormatException {
      _wipe(out);
      rethrow;
    } on Exception {
      // SodiumException (bad MAC), StreamClosedEarlyException (truncated),
      // InvalidHeaderException (corrupt header).
      _wipe(out);
      throw const DecryptionFailedException();
    }
  }

  Stream<List<int>> _stripPrefix(Stream<List<int>> source) async* {
    final head = BytesBuilder();
    var checked = false;
    await for (final chunk in source) {
      if (checked) {
        yield chunk;
        continue;
      }
      head.add(chunk);
      if (head.length < prefixLength) continue;
      final bytes = head.takeBytes();
      _checkPrefix(bytes);
      checked = true;
      if (bytes.length > prefixLength) yield bytes.sublist(prefixLength);
    }
    if (!checked) {
      throw const CryptoFormatException('Attachment file is too short');
    }
  }

  void _checkPrefix(Uint8List bytes) {
    for (var i = 0; i < _magic.length; i++) {
      if (bytes[i] != _magic[i]) {
        throw const CryptoFormatException('Not an ARKEN attachment file');
      }
    }
    if (bytes[_magic.length] != formatVersion) {
      throw const CryptoFormatException('Unsupported attachment version');
    }
  }

  static void _wipe(BytesBuilder builder) {
    final bytes = builder.takeBytes();
    bytes.fillRange(0, bytes.length, 0);
  }

  static Uint8List _keyAd(String attachmentId) =>
      utf8.encode('arken/attachment-key/v1/$attachmentId');
}
