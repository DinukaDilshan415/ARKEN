import 'package:flutter_test/flutter_test.dart';

import 'package:arken/core/crypto/crypto.dart';
import 'package:arken/features/auth/presentation/controllers/vault_controller.dart';
import 'package:arken/features/auth/presentation/controllers/vault_setup_controller.dart';

import '../../../helpers/test_env.dart';

const _password = 'Coffee at 7am, always!';

void main() {
  late TestEnv env;

  setUp(() async => env = await TestEnv.create());
  tearDown(() => env.dispose());

  group('VaultSetupController', () {
    test('start prepares keys in memory without persisting', () async {
      final c = env.container();
      await c.read(vaultSetupProvider.notifier).start(_password);

      final setup = c.read(vaultSetupProvider)!;
      expect(setup.vaultKey.length, 32);
      expect(
        setup.recoveryKey.toDisplayString(),
        matches(RegExp(r'^([0-9A-Z]{4}-){12}[0-9A-Z]{4}$')),
      );
      expect(setup.meta.kdfParams, KdfParams.interactive);
      expect(setup.meta.kdfSalt, hasLength(16));
      expect(setup.meta.vaultId, hasLength(32));

      expect(c.read(vaultControllerProvider).hasVault, isFalse);
      expect(await env.db.select(env.db.vaultMetaTable).get(), isEmpty);
    });

    test('complete persists the vault and leaves it unlocked', () async {
      final c = env.container();
      final setup = c.read(vaultSetupProvider.notifier);
      await setup.start(_password);
      await setup.complete();

      final state = c.read(vaultControllerProvider);
      expect(state.hasVault, isTrue);
      expect(state.isUnlocked, isTrue);
      expect(c.read(vaultSetupProvider), isNull);
      expect(await env.db.select(env.db.vaultMetaTable).get(), hasLength(1));
    });

    test('discard drops the setup', () async {
      final c = env.container();
      await c.read(vaultSetupProvider.notifier).start(_password);
      c.read(vaultSetupProvider.notifier).discard();
      expect(c.read(vaultSetupProvider), isNull);
      expect(
        () => c.read(vaultSetupProvider.notifier).complete(),
        throwsStateError,
      );
    });
  });

  group('VaultController', () {
    test('starts locked when a vault exists', () async {
      final (meta, _) = await env.createVault(_password);
      final state = env.container(meta: meta).read(vaultControllerProvider);
      expect(state.hasVault, isTrue);
      expect(state.isUnlocked, isFalse);
    });

    test('correct password unlocks; lock wipes the key', () async {
      final (meta, _) = await env.createVault(_password);
      final c = env.container(meta: meta);
      final vault = c.read(vaultControllerProvider.notifier);

      await vault.unlockWithPassword(_password);
      expect(c.read(vaultControllerProvider).vaultKey!.length, 32);

      vault.lock();
      // The SecureKey is disposed (sodium_free); touching it now would be a
      // use-after-free, so only the state is checked.
      expect(c.read(vaultControllerProvider).isUnlocked, isFalse);
      expect(c.read(vaultControllerProvider).vaultKey, isNull);
    });

    test('wrong password fails and stays locked', () async {
      final (meta, _) = await env.createVault(_password);
      final c = env.container(meta: meta);
      await expectLater(
        c.read(vaultControllerProvider.notifier).unlockWithPassword('nope'),
        throwsA(isA<DecryptionFailedException>()),
      );
      expect(c.read(vaultControllerProvider).isUnlocked, isFalse);
    });

    test('the unlocked key is the vault key from setup', () async {
      final c1 = env.container();
      await c1.read(vaultSetupProvider.notifier).start(_password);
      final original = c1.read(vaultSetupProvider)!.vaultKey.extractBytes();
      await c1.read(vaultSetupProvider.notifier).complete();
      final meta = c1.read(vaultControllerProvider).meta!;

      final c2 = env.container(meta: meta);
      await c2
          .read(vaultControllerProvider.notifier)
          .unlockWithPassword(_password);
      expect(
        c2.read(vaultControllerProvider).vaultKey!.extractBytes(),
        original,
      );
    });

    test('recovery key shown at setup unwraps the same vault key', () async {
      final (meta, recovery) = await env.createVault(_password);
      final c = env.container(meta: meta);
      await c
          .read(vaultControllerProvider.notifier)
          .unlockWithPassword(_password);
      final viaPassword = c
          .read(vaultControllerProvider)
          .vaultKey!
          .extractBytes();

      final viaRecovery = VaultKeyManager(env.sodium).unwrapWithRecoveryKey(
        wrapped: meta.wrappedByRecovery,
        recoveryKey: RecoveryKey.parse(env.sodium, recovery),
      );
      expect(viaRecovery.extractBytes(), viaPassword);
    });
  });

  group('biometrics', () {
    Future<VaultController> unlockedVault() async {
      final (meta, _) = await env.createVault(_password);
      final c = env.container(meta: meta);
      final vault = c.read(vaultControllerProvider.notifier);
      await vault.unlockWithPassword(_password);
      return vault;
    }

    test('enable stores the key and sets the flag', () async {
      final vault = await unlockedVault();
      expect(await vault.enableBiometrics(), isTrue);
      expect(vault.state.biometricsEnabled, isTrue);
      expect(env.biometrics.hasKey(vault.state.meta!.vaultId), isTrue);
      expect(
        (await env.db.select(env.db.vaultMetaTable).getSingle())
            .biometricsEnabled,
        isTrue,
      );
    });

    test('cancelled enable changes nothing', () async {
      final vault = await unlockedVault();
      env.biometrics.approve = false;
      expect(await vault.enableBiometrics(), isFalse);
      expect(vault.state.biometricsEnabled, isFalse);
    });

    test('enable requires an unlocked vault', () async {
      final vault = await unlockedVault();
      vault.lock();
      expect(vault.enableBiometrics, throwsStateError);
    });

    test('biometric unlock releases the same vault key', () async {
      final vault = await unlockedVault();
      final expected = vault.state.vaultKey!.extractBytes();
      await vault.enableBiometrics();
      vault.lock();

      expect(await vault.unlockWithBiometrics(), BiometricUnlockResult.success);
      expect(vault.state.vaultKey!.extractBytes(), expected);
    });

    test('cancelled biometric prompt stays locked', () async {
      final vault = await unlockedVault();
      await vault.enableBiometrics();
      vault.lock();
      env.biometrics.approve = false;

      expect(
        await vault.unlockWithBiometrics(),
        BiometricUnlockResult.cancelled,
      );
      expect(vault.state.isUnlocked, isFalse);
      expect(vault.state.biometricsEnabled, isTrue);
    });

    test('invalidated key disables biometrics; password still works', () async {
      final vault = await unlockedVault();
      await vault.enableBiometrics();
      vault.lock();
      env.biometrics.invalidated = true;

      expect(
        await vault.unlockWithBiometrics(),
        BiometricUnlockResult.invalidated,
      );
      expect(vault.state.isUnlocked, isFalse);
      expect(vault.state.biometricsEnabled, isFalse);
      expect(env.biometrics.hasKey(vault.state.meta!.vaultId), isFalse);

      await vault.unlockWithPassword(_password);
      expect(vault.state.isUnlocked, isTrue);
    });

    test('disable removes the stored key', () async {
      final vault = await unlockedVault();
      await vault.enableBiometrics();
      await vault.disableBiometrics();
      expect(vault.state.biometricsEnabled, isFalse);
      expect(env.biometrics.hasKey(vault.state.meta!.vaultId), isFalse);
    });
  });
}
