import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';
import 'package:sodium/sodium.dart';

import 'package:arken/features/auth/domain/biometric_key_store.dart';

/// Stores the vault key so that only a biometric check releases it.
///
/// * Android: Keystore key with `setUserAuthenticationRequired` (strong
///   biometrics, every read). The OS shows the prompt and enforces it.
/// * iOS/macOS: Keychain item with `biometryCurrentSet`; the OS prompts, and
///   the item becomes unreadable if biometrics are re-enrolled.
/// * Windows: no OS binding is available, so `local_auth` (Windows Hello)
///   must succeed before the key is read from the credential store.
class PlatformBiometricKeyStore implements BiometricKeyStore {
  PlatformBiometricKeyStore(
    this._sodium, {
    LocalAuthentication? localAuth,
    FlutterSecureStorage? storage,
  }) : _auth = localAuth ?? LocalAuthentication(),
       _storage = storage ?? _biometricStorage;

  final Sodium _sodium;
  final LocalAuthentication _auth;
  final FlutterSecureStorage _storage;

  static const _biometricStorage = FlutterSecureStorage(
    aOptions: AndroidOptions.biometric(
      enforceBiometrics: true,
      requireBiometricsPerOperation: true,
      biometricType: AndroidBiometricType.strongBiometricOnly,
      // Separate namespace: an invalidated biometric key may reset this
      // store, which must never touch the database key.
      storageNamespace: 'arken_biometric',
      biometricPromptTitle: 'Unlock ARKEN',
      biometricPromptSubtitle: 'Confirm your fingerprint',
      biometricPromptNegativeButton: 'Use password',
    ),
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.passcode,
      accessControlFlags: [AccessControlFlag.biometryCurrentSet],
    ),
    mOptions: MacOsOptions(
      accessibility: KeychainAccessibility.passcode,
      accessControlFlags: [AccessControlFlag.biometryCurrentSet],
    ),
  );

  /// Whether the OS itself gates the stored item behind biometrics.
  static bool get _osEnforced =>
      Platform.isAndroid || Platform.isIOS || Platform.isMacOS;

  String _entry(String vaultId) => 'arken.vault_key.$vaultId';

  @override
  Future<BiometricAvailability> availability() async {
    try {
      if (!await _auth.isDeviceSupported()) {
        return const BiometricAvailability.unavailable();
      }
      if (Platform.isWindows) {
        return const BiometricAvailability.available(
          BiometricKind.windowsHello,
        );
      }
      final types = await _auth.getAvailableBiometrics();
      if (types.isEmpty) return const BiometricAvailability.unavailable();
      if (types.contains(BiometricType.face) &&
          !types.contains(BiometricType.fingerprint)) {
        return const BiometricAvailability.available(BiometricKind.face);
      }
      return const BiometricAvailability.available(BiometricKind.fingerprint);
    } on PlatformException {
      return const BiometricAvailability.unavailable();
    } on LocalAuthException {
      return const BiometricAvailability.unavailable();
    }
  }

  @override
  Future<bool> store({
    required String vaultId,
    required SecureKey vaultKey,
  }) async {
    // Confirm the user can pass the check before relying on it.
    if (!await _authenticate('Confirm to enable biometric unlock')) {
      return false;
    }
    final encoded = vaultKey.runUnlockedSync(base64.encode);
    try {
      await _storage.write(key: _entry(vaultId), value: encoded);
      return true;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<SecureKey?> read({required String vaultId}) async {
    if (!_osEnforced && !await _authenticate('Unlock your ARKEN vault')) {
      return null;
    }
    final String? encoded;
    try {
      encoded = await _storage.read(key: _entry(vaultId));
    } on PlatformException catch (e) {
      if (_isCancellation(e)) return null;
      throw const BiometricKeyInvalidatedException();
    }
    if (encoded == null) throw const BiometricKeyInvalidatedException();

    final bytes = base64.decode(encoded);
    try {
      return _sodium.secureCopy(bytes);
    } finally {
      bytes.fillRange(0, bytes.length, 0);
    }
  }

  @override
  Future<void> clear({required String vaultId}) async {
    try {
      await _storage.delete(key: _entry(vaultId));
    } on PlatformException {
      // Already gone or inaccessible; nothing left to protect.
    }
  }

  Future<bool> _authenticate(String reason) async {
    try {
      return await _auth.authenticate(
        localizedReason: reason,
        biometricOnly: !Platform.isWindows,
        persistAcrossBackgrounding: true,
      );
    } on LocalAuthException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  static bool _isCancellation(PlatformException e) {
    final text = '${e.code} ${e.message}'.toLowerCase();
    // errSecUserCanceled is -128 on Apple platforms.
    return text.contains('cancel') || text.contains('-128');
  }
}
