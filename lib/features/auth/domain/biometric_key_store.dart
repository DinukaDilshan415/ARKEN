import 'package:sodium/sodium_sumo.dart';

/// What kind of biometric the device offers, for labels and icons.
enum BiometricKind {
  fingerprint('fingerprint'),
  face('face'),
  windowsHello('Windows Hello'),
  generic('biometrics');

  const BiometricKind(this.label);
  final String label;
}

class BiometricAvailability {
  const BiometricAvailability.available(BiometricKind this.kind)
    : isAvailable = true;
  const BiometricAvailability.unavailable() : isAvailable = false, kind = null;

  final bool isAvailable;
  final BiometricKind? kind;
}

/// The biometric-protected copy of the vault key was removed or invalidated
/// (e.g. fingerprints were re-enrolled). The user must use the password.
class BiometricKeyInvalidatedException implements Exception {
  const BiometricKeyInvalidatedException();
}

/// Keeps a copy of the vault key that is only released after a successful
/// biometric check.
abstract interface class BiometricKeyStore {
  Future<BiometricAvailability> availability();

  /// Stores [vaultKey] for [vaultId]. Returns false if the user cancelled
  /// or failed the biometric check.
  Future<bool> store({required String vaultId, required SecureKey vaultKey});

  /// Prompts for biometrics and returns the vault key, or null if the user
  /// cancelled/failed. Throws [BiometricKeyInvalidatedException] if the
  /// stored key is gone or no longer usable.
  Future<SecureKey?> read({required String vaultId});

  Future<void> clear({required String vaultId});
}
