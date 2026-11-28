import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:local_auth/local_auth.dart';
import 'package:local_auth_platform_interface/local_auth_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:sodium/sodium_sumo.dart';

import 'package:arken/features/auth/data/platform_biometric_key_store.dart';
import 'package:arken/features/auth/domain/biometric_key_store.dart';

/// Scripted local_auth platform.
class FakeLocalAuth extends LocalAuthPlatform with MockPlatformInterfaceMixin {
  bool supported = true;
  List<BiometricType> enrolled = [BiometricType.fingerprint];

  /// What the next prompt does: true/false, or an exception to throw.
  Object result = true;
  var prompts = 0;

  @override
  Future<bool> authenticate({
    required String localizedReason,
    required Iterable<AuthMessages> authMessages,
    AuthenticationOptions options = const AuthenticationOptions(),
  }) async {
    prompts++;
    final r = result;
    if (r is Exception) throw r;
    return r as bool;
  }

  @override
  Future<bool> isDeviceSupported() async => supported;

  @override
  Future<bool> deviceSupportsBiometrics() async => supported;

  @override
  Future<List<BiometricType>> getEnrolledBiometrics() async => enrolled;

  @override
  Future<bool> stopAuthentication() async => true;
}

void main() {
  late SodiumSumo sodium;
  late FakeLocalAuth auth;
  late PlatformBiometricKeyStore store;
  const storage = FlutterSecureStorage();
  const vaultId = '0123456789abcdef0123456789abcdef';
  const entry = 'arken.vault_key.$vaultId';

  setUpAll(() async => sodium = await SodiumSumoInit.init());
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    auth = FakeLocalAuth();
    LocalAuthPlatform.instance = auth;
    store = PlatformBiometricKeyStore(
      sodium,
      localAuth: LocalAuthentication(),
      storage: storage,
    );
  });

  group('availability', () {
    test('unsupported device', () async {
      auth.supported = false;
      expect((await store.availability()).isAvailable, isFalse);
    });

    test('Windows reports Windows Hello', () async {
      final a = await store.availability();
      expect(a.isAvailable, isTrue);
      expect(a.kind, BiometricKind.windowsHello);
    }, skip: !Platform.isWindows);

    test('face-only devices report face; others fingerprint', () async {
      auth.enrolled = [BiometricType.face];
      expect((await store.availability()).kind, BiometricKind.face);
      auth.enrolled = [BiometricType.face, BiometricType.fingerprint];
      expect((await store.availability()).kind, BiometricKind.fingerprint);
      auth.enrolled = [];
      expect((await store.availability()).isAvailable, isFalse);
    }, skip: Platform.isWindows);

    test('a platform error means unavailable', () async {
      auth.supported = true;
      LocalAuthPlatform.instance = _ThrowingAuth();
      expect((await store.availability()).isAvailable, isFalse);
    });
  });

  group('store', () {
    test('asks for biometrics, then saves the key', () async {
      final key = sodium.secureRandom(32);
      expect(await store.store(vaultId: vaultId, vaultKey: key), isTrue);
      expect(auth.prompts, 1);
      expect(await storage.read(key: entry), isNotNull);
      // Never the raw key bytes as text.
      expect(await storage.read(key: entry), isNot(contains(vaultId)));
    });

    test('declined or failed prompt stores nothing', () async {
      auth.result = false;
      expect(
        await store.store(vaultId: vaultId, vaultKey: sodium.secureRandom(32)),
        isFalse,
      );
      auth.result = const LocalAuthException(
        code: LocalAuthExceptionCode.userCanceled,
      );
      expect(
        await store.store(vaultId: vaultId, vaultKey: sodium.secureRandom(32)),
        isFalse,
      );
      expect(await storage.containsKey(key: entry), isFalse);
    });
  });

  group('read', () {
    test('returns the stored key after a successful prompt', () async {
      final key = sodium.secureRandom(32);
      await store.store(vaultId: vaultId, vaultKey: key);
      final back = await store.read(vaultId: vaultId);
      expect(back!.extractBytes(), key.extractBytes());
    });

    test('cancelled prompt returns null and keeps the key', () async {
      await store.store(vaultId: vaultId, vaultKey: sodium.secureRandom(32));
      auth.result = false;
      expect(await store.read(vaultId: vaultId), isNull);
      expect(await storage.containsKey(key: entry), isTrue);
    }, skip: !Platform.isWindows); // OS-enforced platforms prompt natively

    test('missing key means invalidated', () async {
      await expectLater(
        store.read(vaultId: vaultId),
        throwsA(isA<BiometricKeyInvalidatedException>()),
      );
    });

    test('keys are per vault', () async {
      await store.store(vaultId: vaultId, vaultKey: sodium.secureRandom(32));
      await expectLater(
        store.read(vaultId: 'ffffffffffffffffffffffffffffffff'),
        throwsA(isA<BiometricKeyInvalidatedException>()),
      );
    });
  });

  test('clear removes the stored key', () async {
    await store.store(vaultId: vaultId, vaultKey: sodium.secureRandom(32));
    await store.clear(vaultId: vaultId);
    expect(await storage.containsKey(key: entry), isFalse);
    await store.clear(vaultId: vaultId); // idempotent
  });
}

class _ThrowingAuth extends FakeLocalAuth {
  @override
  Future<bool> isDeviceSupported() async =>
      throw PlatformException(code: 'boom');
}
