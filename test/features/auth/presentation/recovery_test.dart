import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:arken/core/crypto/crypto.dart';
import 'package:arken/core/database/database_provider.dart';
import 'package:arken/core/database/vault_database_opener.dart';
import 'package:arken/features/auth/data/drift_vault_meta_repository.dart';
import 'package:arken/features/auth/data/recovery_kit_document.dart';
import 'package:arken/features/auth/domain/vault_meta.dart';
import 'package:arken/features/auth/presentation/controllers/vault_controller.dart';
import 'package:arken/features/items/data/item_providers.dart';
import 'package:arken/features/items/domain/vault_item.dart';

import '../../../helpers/test_env.dart';

const _password = 'Coffee at 7am, always!';
const _newPassword = 'Tea at 9pm, never late!';

void main() {
  late TestEnv env;
  late VaultMeta meta;
  late String recoveryKey;

  setUp(() async {
    env = await TestEnv.create();
    (meta, recoveryKey) = await env.createVault(_password);
  });
  tearDown(() => env.dispose());

  /// A container on the stored meta, as after an app restart.
  Future<ProviderContainer> restart() async {
    final stored = await DriftVaultMetaRepository(env.db).load();
    return env.container(meta: stored);
  }

  Future<bool> opensWith(String password) async {
    final c = await restart();
    try {
      await c
          .read(vaultControllerProvider.notifier)
          .unlockWithPassword(password);
      return true;
    } on DecryptionFailedException {
      return false;
    }
  }

  group('recover with the Recovery Kit', () {
    test('sets a new master password and keeps every item', () async {
      // An item encrypted with the vault key before recovery.
      var c = env.container(meta: meta);
      await c
          .read(vaultControllerProvider.notifier)
          .unlockWithPassword(_password);
      await c
          .read(itemRepositoryProvider)
          .create(
            templateId: 'login',
            content: const ItemContent(title: 'Gmail'),
          );
      c.read(vaultControllerProvider.notifier).lock();

      c = await restart();
      await c
          .read(vaultControllerProvider.notifier)
          .recoverWithRecoveryKey(
            recoveryKey: recoveryKey.toLowerCase().replaceAll('-', ' '),
            newPassword: _newPassword,
          );
      expect(c.read(vaultControllerProvider).isUnlocked, isTrue);
      expect(
        (await c.read(itemRepositoryProvider).getAll()).single.title,
        'Gmail',
      );

      expect(await opensWith(_password), isFalse, reason: 'old password');
      expect(await opensWith(_newPassword), isTrue);
      // The same recovery key still works afterwards.
      final again = await restart();
      again
          .read(vaultControllerProvider.notifier)
          .verifyRecoveryKey(recoveryKey);
    });

    test(
      'rejects malformed and wrong keys without changing anything',
      () async {
        final c = await restart();
        final vault = c.read(vaultControllerProvider.notifier);
        expect(
          () => vault.verifyRecoveryKey('7KQ4-M2XP'),
          throwsA(
            isA<InvalidRecoveryKeyException>().having(
              (e) => e.malformed,
              'malformed',
              true,
            ),
          ),
        );
        final other = RecoveryKey.generate(env.sodium);
        final wrong = other.toDisplayString();
        other.dispose();
        await expectLater(
          vault.recoverWithRecoveryKey(
            recoveryKey: wrong,
            newPassword: _newPassword,
          ),
          throwsA(
            isA<InvalidRecoveryKeyException>().having(
              (e) => e.malformed,
              'malformed',
              false,
            ),
          ),
        );
        expect(c.read(vaultControllerProvider).isUnlocked, isFalse);
        expect(await opensWith(_password), isTrue);
      },
    );
  });

  group('change master password', () {
    test('needs the current password; then only the new one works', () async {
      final c = env.container(meta: meta);
      final vault = c.read(vaultControllerProvider.notifier);
      await vault.unlockWithPassword(_password);
      await expectLater(
        vault.changeMasterPassword(
          currentPassword: 'not it',
          newPassword: _newPassword,
        ),
        throwsA(isA<WrongMasterPasswordException>()),
      );
      await vault.changeMasterPassword(
        currentPassword: _password,
        newPassword: _newPassword,
      );
      expect(c.read(vaultControllerProvider).isUnlocked, isTrue);
      expect(await opensWith(_password), isFalse);
      expect(await opensWith(_newPassword), isTrue);
      // The salt is fresh.
      final stored = await DriftVaultMetaRepository(env.db).load();
      expect(stored!.kdfSalt, isNot(meta.kdfSalt));
    });
  });

  group('new Recovery Kit', () {
    test('replaces the key: the old kit stops working', () async {
      final c = env.container(meta: meta);
      final vault = c.read(vaultControllerProvider.notifier);
      await vault.unlockWithPassword(_password);
      await expectLater(
        vault.createNewRecoveryKey(currentPassword: 'nope'),
        throwsA(isA<WrongMasterPasswordException>()),
      );
      final fresh = await vault.createNewRecoveryKey(
        currentPassword: _password,
      );
      final newKey = fresh.toDisplayString();
      fresh.dispose();
      expect(newKey, isNot(recoveryKey));

      final after = await restart();
      final v = after.read(vaultControllerProvider.notifier);
      expect(
        () => v.verifyRecoveryKey(recoveryKey),
        throwsA(isA<InvalidRecoveryKeyException>()),
      );
      v.verifyRecoveryKey(newKey);
      // The master password is unaffected.
      expect(await opensWith(_password), isTrue);
    });
  });

  group('erase vault', () {
    test('deletes the database, files and record; a new vault works', () async {
      final c = env.container(meta: meta);
      await c
          .read(vaultControllerProvider.notifier)
          .unlockWithPassword(_password);
      final item = await c
          .read(itemRepositoryProvider)
          .create(
            templateId: 'login',
            content: const ItemContent(title: 'Gmail'),
          );
      await c
          .read(attachmentRepositoryProvider)
          .add(
            itemId: item.id,
            name: 'a.pdf',
            source: Stream.value(utf8.encode('%PDF')),
          );
      final paths = vaultSwapPaths(env.directory, meta.vaultId);
      expect(paths.db.existsSync(), isTrue);
      expect(paths.attachments.existsSync(), isTrue);

      await c.read(vaultEraserProvider)();
      final state = c.read(vaultControllerProvider);
      expect(state.hasVault, isFalse);
      expect(state.isUnlocked, isFalse);
      expect(paths.db.existsSync(), isFalse);
      expect(paths.attachments.existsSync(), isFalse);
      expect(await DriftVaultMetaRepository(env.db).load(), isNull);
      expect(env.biometrics.hasKey(meta.vaultId), isFalse);

      // Starting over creates a working vault.
      final (fresh, _) = await env.createVault(_newPassword);
      expect(fresh.vaultId, isNot(meta.vaultId));
    });

    test('works from the locked screen too', () async {
      final c = await restart();
      await c.read(vaultEraserProvider)();
      expect(c.read(vaultControllerProvider).hasVault, isFalse);
      expect(
        File(vaultSwapPaths(env.directory, meta.vaultId).db.path).existsSync(),
        isFalse,
      );
    });
  });

  test('the Recovery Kit PDF is a valid document', () async {
    final pdf = await RecoveryKitDocument.build(
      displayKey: recoveryKey,
      created: '1 Dec 2026',
    );
    expect(ascii.decode(pdf.sublist(0, 5)), '%PDF-');
    expect(pdf.length, greaterThan(1000));
  });
}
