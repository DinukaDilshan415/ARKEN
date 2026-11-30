import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:arken/core/crypto/crypto.dart';
import 'package:arken/features/auth/presentation/controllers/vault_controller.dart';
import 'package:arken/features/items/domain/item_repository.dart';

import 'meta_database.dart';
import 'vault_database.dart';
import 'vault_database_opener.dart';

/// The metadata database (vault_meta). Overridden in `main()` and tests.
final metaDatabaseProvider = Provider<MetaDatabase>(
  (ref) => throw UnimplementedError('metaDatabaseProvider must be overridden'),
);

/// App support directory, resolved once at startup in `main()`.
final appSupportDirectoryProvider = Provider<Directory>(
  (ref) => throw UnimplementedError('appSupportDirectoryProvider not set'),
);

final databaseKeyDerivationProvider = Provider<DatabaseKeyDerivation>(
  (ref) => DatabaseKeyDerivation(ref.watch(sodiumProvider)),
);

final _closing = Expando<Future<void>>();

/// Closes [db] once; later calls return the same future. Await it before
/// touching the database file (e.g. the restore swap).
Future<void> closeVaultDatabase(VaultDatabase db) =>
    _closing[db] ??= db.close();

typedef VaultDatabaseFactory = VaultDatabase Function({
  required String vaultId,
  required String keyHex,
});

/// How the vault database is opened. Tests swap in an in-memory database.
final vaultDatabaseFactoryProvider = Provider<VaultDatabaseFactory>((ref) {
  final dir = ref.watch(appSupportDirectoryProvider);
  return ({required vaultId, required keyHex}) {
    recoverInterruptedSwap(dir, vaultId);
    return openVaultDatabase(directory: dir, vaultId: vaultId, keyHex: keyHex);
  };
});

/// The open vault database for the current unlock session. Throws
/// [VaultLockedException] while locked; closed when the session ends.
final vaultDatabaseProvider = Provider<VaultDatabase>((ref) {
  final (vaultId, session) = ref.watch(
    vaultControllerProvider.select((s) => (s.meta?.vaultId, s.sessionId)),
  );
  final vaultKey = ref.read(vaultControllerProvider).vaultKey;
  if (vaultId == null || session == null || vaultKey == null) {
    throw const VaultLockedException();
  }
  final keyHex = ref
      .read(databaseKeyDerivationProvider)
      .deriveDatabaseKeyHex(vaultKey);
  final db = ref.read(vaultDatabaseFactoryProvider)(
    vaultId: vaultId,
    keyHex: keyHex,
  );
  void close() => unawaited(closeVaultDatabase(db));

  ref.read(vaultControllerProvider.notifier).onSessionEnd(close);
  ref.onDispose(close);
  return db;
});

/// Erases the vault from this device: locks, closes the database, deletes
/// its files, the biometric key, the vault record and app settings tied to
/// it (last backup). See `VaultController.eraseVault`.
final vaultEraserProvider = Provider<Future<void> Function()>(
  (ref) => () async {
    final vault = ref.read(vaultControllerProvider);
    final db = vault.sessionId != null ? ref.read(vaultDatabaseProvider) : null;
    final dir = ref.read(appSupportDirectoryProvider);
    await ref
        .read(vaultControllerProvider.notifier)
        .eraseVault(
          closeDatabase: db == null ? null : () => closeVaultDatabase(db),
          deleteFiles: (id) => deleteVaultFiles(dir, id),
        );
    final meta = ref.read(metaDatabaseProvider);
    await meta.delete(meta.settingsTable).go();
  },
);
