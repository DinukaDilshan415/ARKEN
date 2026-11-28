import 'package:flutter_riverpod/misc.dart' show ProviderException;
import 'package:flutter_test/flutter_test.dart';

import 'package:arken/core/crypto/crypto.dart';
import 'package:arken/core/database/database_provider.dart';
import 'package:arken/core/database/vault_database.dart';
import 'package:arken/core/database/vault_database_opener.dart';
import 'package:arken/core/database/sqlcipher_executor.dart';
import 'package:arken/features/auth/presentation/controllers/vault_controller.dart';
import 'package:arken/features/items/data/built_in_templates.dart';
import 'package:arken/features/items/data/item_providers.dart';
import 'package:arken/features/items/domain/item_repository.dart';
import 'package:arken/features/items/domain/vault_item.dart';

import '../../../helpers/test_env.dart';

const _password = 'Coffee at 7am, always!';

/// End-to-end through Riverpod with real SQLCipher files on disk.
/// Riverpod 3 wraps errors thrown while building a provider, once per
/// dependency level.
Object? _rootCause(Object? e) =>
    e is ProviderException ? _rootCause(e.exception) : e;

final _throwsLocked = throwsA(
  predicate((e) => _rootCause(e) is VaultLockedException, 'VaultLocked'),
);

void main() {
  late TestEnv env;

  setUp(() async => env = await TestEnv.create());
  tearDown(() => env.dispose());

  test('locked vault has no item repository', () async {
    final (meta, _) = await env.createVault(_password);
    final c = env.container(meta: meta);
    expect(() => c.read(itemRepositoryProvider), _throwsLocked);
  });

  test('vault database is keyed with HKDF(vault key)', () async {
    final (meta, _) = await env.createVault(_password);
    final c = env.container(meta: meta);
    final vault = c.read(vaultControllerProvider.notifier);
    await vault.unlockWithPassword(_password);

    final repo = c.read(itemRepositoryProvider);
    await repo.create(
      templateId: 'note',
      content: const ItemContent(title: 'hello'),
    );
    final expectedHex = DatabaseKeyDerivation(env.sodium)
        .deriveDatabaseKeyHex(c.read(vaultControllerProvider).vaultKey!);
    vault.lock();
    await Future<void>.delayed(const Duration(milliseconds: 50));

    // Opening the file directly with the derived key works...
    final file = vaultDatabaseFile(env.directory, meta.vaultId);
    expect(file.existsSync(), isTrue);
    final direct = VaultDatabase(sqlCipherFileExecutor(file, expectedHex));
    expect(await direct.select(direct.itemsTable).get(), hasLength(1));
    await direct.close();

    // ...and with the raw vault key (not derived) it does not.
    final rawHex = env.sodium.bin2hex(env.sodium.randombytes.buf(32));
    final wrong = VaultDatabase(sqlCipherFileExecutor(file, rawHex));
    await expectLater(wrong.select(wrong.itemsTable).get(), throwsA(anything));
    await wrong.close();
  });

  test('items persist across lock and unlock', () async {
    final (meta, _) = await env.createVault(_password);
    final c = env.container(meta: meta);
    final vault = c.read(vaultControllerProvider.notifier);

    await vault.unlockWithPassword(_password);
    await c
        .read(itemRepositoryProvider)
        .create(
          templateId: 'login',
          content: const ItemContent(
            title: 'Gmail',
            fields: {'password': 'p@ss'},
          ),
        );
    vault.lock();

    await vault.unlockWithPassword(_password);
    final items = await c.read(itemRepositoryProvider).getAll();
    expect(items.single.title, 'Gmail');
    expect(items.single.content.fields['password'], 'p@ss');
  });

  test('lock disposes the session repository', () async {
    final (meta, _) = await env.createVault(_password);
    final c = env.container(meta: meta);
    final vault = c.read(vaultControllerProvider.notifier);
    await vault.unlockWithPassword(_password);

    // Keep the provider alive like a screen would.
    final sub = c.listen(itemRepositoryProvider, (_, _) {});
    final repo = sub.read();
    await repo.getAll();

    vault.lock();
    await expectLater(repo.getAll(), throwsA(isA<VaultLockedException>()));
    expect(() => c.read(itemRepositoryProvider), _throwsLocked);
    sub.close();
  });

  test('new unlock session gets a fresh repository', () async {
    final (meta, _) = await env.createVault(_password);
    final c = env.container(meta: meta);
    final vault = c.read(vaultControllerProvider.notifier);
    await vault.unlockWithPassword(_password);
    final first = c.read(itemRepositoryProvider);
    vault.lock();
    await vault.unlockWithPassword(_password);
    expect(identical(c.read(itemRepositoryProvider), first), isFalse);
  });

  test('templates are available while unlocked', () async {
    final (meta, _) = await env.createVault(_password);
    final c = env.container(meta: meta);
    await c
        .read(vaultControllerProvider.notifier)
        .unlockWithPassword(_password);
    final templates = await c.read(templateRepositoryProvider).getAll();
    expect(templates.map((t) => t.id), BuiltInTemplates.all.map((t) => t.id));
    expect(templates.first.field('password')!.sensitive, isTrue);
  });

  test('vault database file is per vault id', () async {
    final (meta, _) = await env.createVault(_password);
    final c = env.container(meta: meta);
    await c
        .read(vaultControllerProvider.notifier)
        .unlockWithPassword(_password);
    await c.read(templateRepositoryProvider).getAll();
    expect(
      env.directory.listSync().map((f) => f.uri.pathSegments.last),
      contains('vault_${meta.vaultId}.db'),
    );
    expect(c.read(appSupportDirectoryProvider).path, env.directory.path);
  });
}
