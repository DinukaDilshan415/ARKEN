import 'dart:io';

import 'package:path/path.dart' as p;

import 'sqlcipher_executor.dart';
import 'vault_database.dart';

/// File holding one vault's contents. Named per vault id so a stale file
/// from an older vault can never be opened with the wrong key.
File vaultDatabaseFile(Directory dir, String vaultId) {
  if (!RegExp(r'^[0-9a-f]{32}$').hasMatch(vaultId)) {
    throw ArgumentError.value(vaultId, 'vaultId', 'must be 32 hex chars');
  }
  return File(p.join(dir.path, 'vault_$vaultId.db'));
}

/// Files used while swapping in a restored vault (see `docs/backup.md`).
({
  File db,
  File backup,
  File restoring,
  Directory attachments,
  Directory attachmentsBackup,
  Directory attachmentsRestoring,
})
vaultSwapPaths(Directory dir, String vaultId) {
  final db = vaultDatabaseFile(dir, vaultId);
  final att = p.join(dir.path, 'attachments', vaultId);
  return (
    db: db,
    backup: File('${db.path}.bak'),
    restoring: File(p.join(dir.path, 'vault_$vaultId.restoring.db')),
    attachments: Directory(att),
    attachmentsBackup: Directory('$att.bak'),
    attachmentsRestoring: Directory('$att.restoring'),
  );
}

/// Repairs a restore swap that was interrupted (app killed between renames):
/// if the live file is missing but its `.bak` exists, put it back. Leftover
/// temporary files from an unfinished restore are deleted.
void recoverInterruptedSwap(Directory dir, String vaultId) {
  final f = vaultSwapPaths(dir, vaultId);
  if (!f.db.existsSync() && f.backup.existsSync()) {
    f.backup.renameSync(f.db.path);
  }
  if (!f.attachments.existsSync() && f.attachmentsBackup.existsSync()) {
    f.attachmentsBackup.renameSync(f.attachments.path);
  }
  for (final leftover in [f.restoring, f.backup]) {
    if (leftover.existsSync()) leftover.deleteSync();
  }
  for (final leftover in [f.attachmentsRestoring, f.attachmentsBackup]) {
    if (leftover.existsSync()) leftover.deleteSync(recursive: true);
  }
}

/// Deletes every file of the vault [vaultId]: its database (with SQLite
/// journals), encrypted attachments and any restore leftovers. Only
/// ciphertext is stored, so plain deletion is enough. The database must be
/// closed first.
Future<void> deleteVaultFiles(Directory dir, String vaultId) async {
  final f = vaultSwapPaths(dir, vaultId);
  final files = [
    for (final db in [f.db, f.backup, f.restoring]) ...[
      db,
      for (final suffix in ['-wal', '-shm', '-journal'])
        File('${db.path}$suffix'),
    ],
  ];
  for (final file in files) {
    if (file.existsSync()) await file.delete();
  }
  for (final d in [
    f.attachments,
    f.attachmentsBackup,
    f.attachmentsRestoring,
  ]) {
    if (d.existsSync()) await d.delete(recursive: true);
  }
}

/// Opens (creating if needed) the vault database. [keyHex] must be the
/// HKDF-derived key from `DatabaseKeyDerivation.deriveDatabaseKeyHex`.
VaultDatabase openVaultDatabase({
  required Directory directory,
  required String vaultId,
  required String keyHex,
}) => VaultDatabase(
  sqlCipherFileExecutor(vaultDatabaseFile(directory, vaultId), keyHex),
);
