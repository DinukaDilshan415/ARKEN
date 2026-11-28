/// Base type for all errors raised by `lib/core/crypto`.
///
/// Messages never contain key material, passwords or plaintext.
sealed class CryptoException implements Exception {
  const CryptoException(this.message);

  final String message;

  @override
  String toString() => '$runtimeType: $message';
}

/// Authenticated decryption failed: wrong key/password, or the data was
/// tampered with or corrupted. Deliberately does not say which.
final class DecryptionFailedException extends CryptoException {
  const DecryptionFailedException([super.message = 'Decryption failed']);
}

/// Serialized crypto data (or a recovery key) is malformed.
final class CryptoFormatException extends CryptoException {
  const CryptoFormatException(super.message);
}
