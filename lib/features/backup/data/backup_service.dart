import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sodium/sodium_sumo.dart';

import 'package:arken/core/crypto/crypto.dart';
import 'package:arken/core/database/database_provider.dart';
import 'package:arken/core/database/sqlcipher_executor.dart';
import 'package:arken/core/database/vault_database.dart';
import 'package:arken/core/database/vault_database_opener.dart';
import 'package:arken/features/auth/presentation/controllers/auth_providers.dart';
import 'package:arken/features/auth/presentation/controllers/vault_controller.dart';
import 'package:arken/features/backup/domain/backup_models.dart';
import 'package:arken/features/items/data/drift_attachment_repository.dart';
import 'package:arken/features/items/data/drift_item_repository.dart';
import 'package:arken/features/items/data/drift_template_repository.dart';
import 'package:arken/features/items/data/item_providers.dart';
import 'package:arken/features/items/domain/attachment.dart';
import 'package:arken/features/items/domain/item_category.dart';
import 'package:arken/features/items/domain/item_repository.dart';
import 'package:arken/features/settings/presentation/controllers/settings_controller.dart';

import 'backup_codec.dart';
import 'backup_files.dart';
import 'backup_format.dart';
import 'backup_reader.dart';
import 'backup_writer.dart';

/// A backup whose password and contents have been verified. Holds the
/// derived key until [dispose] (call it when leaving the restore screen).
class VerifiedBackup {
  VerifiedBackup._(this.file, this.preview, this._key);

  final File file;
  final BackupPreview preview;
  SecureKey? _key;

  SecureKey get key => _key ?? (throw StateError('Backup was disposed'));

  void dispose() {
    _key?.dispose();
    _key = null;
  }
}

/// Export, verify and restore `.arken` backups. See `docs/backup.md`.
class BackupService {
  BackupService(this._ref);

  final Ref _ref;

  SodiumSumo get _sodium => _ref.read(sodiumProvider);

  // ------------------------------------------------------------------ export

  /// Writes an encrypted backup of the unlocked vault to [destination].
  /// Returns null if the user cancelled a file dialog.
  ///
  /// Throws [WrongMasterPasswordException] if [kind] is master and
  /// [password] doesn't unlock this vault.
  Future<BackupResult?> export({
    required BackupPasswordKind kind,
    required String password,
    required BackupDestination destination,
    void Function(double progress)? onProgress,
  }) async {
    final vault = _ref.read(vaultControllerProvider);
    final meta = vault.meta;
    if (meta == null || !vault.isUnlocked) {
      throw const VaultLockedException();
    }
    final kdf = _ref.read(keyDerivationProvider);

    if (kind == BackupPasswordKind.master) {
      final masterKey = await kdf.deriveMasterKeyIsolated(
        password: password,
        salt: meta.kdfSalt,
        params: meta.kdfParams,
      );
      try {
        _ref
            .read(vaultKeyManagerProvider)
            .unwrapWithMasterKey(
              wrapped: meta.wrappedByMaster,
              masterKey: masterKey,
            )
            .dispose();
      } on DecryptionFailedException {
        throw const WrongMasterPasswordException();
      } finally {
        masterKey.dispose();
      }
    }

    final now = _ref.read(clockForBackupProvider)();
    final header = BackupHeader(
      passwordKind: kind,
      kdfParams: _ref.read(kdfParamsProvider),
      salt: kdf.generateSalt(),
    );
    final key = await kdf.deriveMasterKeyIsolated(
      password: password,
      salt: header.salt,
      params: header.kdfParams,
    );
    try {
      final attachments = _ref.read(attachmentRepositoryProvider);
      final items = await _ref
          .read(itemRepositoryProvider)
          .getAll(includeDeleted: true);
      final all = await attachments.listAll();
      final itemRepo = _ref.read(itemRepositoryProvider);
      final contents = BackupContents(
        templates: await _ref.read(templateRepositoryProvider).getAll(),
        items: items,
        history: [for (final i in items) ...await itemRepo.history(i.id)],
        attachments: [for (final a in all) (a, () => attachments.open(a.id))],
        createdAt: now,
        platform: Platform.operatingSystem,
      );

      final file = await destination.chooseFile(backupFileName(now));
      if (file == null) return null;
      final bytes = await BackupWriter(_sodium).writeFile(
        file: file,
        header: header,
        key: key,
        contents: contents,
        onProgress: onProgress,
      );
      final location = await destination.finish(file);
      if (location == null) return null;

      await _ref.read(settingsControllerProvider.notifier).recordBackup(now);
      return BackupResult(
        fileName: file.uri.pathSegments.last,
        location: location,
        bytes: bytes,
        itemCount: items.where((i) => !i.isDeleted).length,
        attachmentCount: all.length,
      );
    } finally {
      key.dispose();
    }
  }

  static String backupFileName(DateTime t) {
    String two(int n) => n.toString().padLeft(2, '0');
    final l = t.toLocal();
    return 'ARKEN_Backup_${l.year}-${two(l.month)}-${two(l.day)}_'
        '${two(l.hour)}${two(l.minute)}.${BackupFormat.fileExtension}';
  }

  // ------------------------------------------------------------------ verify

  /// Checks the header, derives the key and decrypts the whole file to
  /// verify it, without writing anything.
  ///
  /// Throws [BackupFormatException], [BackupWrongPasswordException] or
  /// [BackupCorruptException].
  Future<VerifiedBackup> verify(File file, String password) async {
    final header = await BackupHeader.read(file);
    final key = await _ref
        .read(keyDerivationProvider)
        .deriveMasterKeyIsolated(
          password: password,
          salt: header.salt,
          params: header.kdfParams,
        );
    try {
      final categories = <String>{};
      final info = await BackupReader(_sodium).read(
        file,
        key,
        onRecord: (r) async {
          if (r.type != RecordType.item) return;
          final item = BackupCodec.itemFrom(r.json);
          final c = ItemCategories.forTemplate(item.templateId);
          if (c != null && !item.isDeleted) categories.add(c.id);
        },
      );
      return VerifiedBackup._(
        file,
        BackupPreview(
          createdAt: info.createdAt,
          platform: info.platform,
          itemCount: info.items,
          trashedItemCount: info.trashedItems,
          attachmentCount: info.attachments,
          attachmentBytes: info.attachmentBytes,
          categoryCount: categories.length,
          passwordKind: header.passwordKind,
        ),
        key,
      );
    } catch (_) {
      key.dispose();
      rethrow;
    }
  }

  // ----------------------------------------------------------------- restore

  /// Restores [backup] into a temporary database next to the live one, then
  /// swaps it in. The live vault is untouched unless everything succeeds.
  Future<RestoreResult> restore(
    VerifiedBackup backup,
    RestoreMode mode, {
    void Function(double progress)? onProgress,
  }) async {
    final vault = _ref.read(vaultControllerProvider);
    final meta = vault.meta;
    final vaultKey = vault.vaultKey;
    if (meta == null || vaultKey == null) throw const VaultLockedException();

    final dir = _ref.read(appSupportDirectoryProvider);
    final paths = vaultSwapPaths(dir, meta.vaultId);
    final liveDb = _ref.read(vaultDatabaseProvider);
    await _deleteRestoringFiles(paths);

    final keyHex = _ref
        .read(databaseKeyDerivationProvider)
        .deriveDatabaseKeyHex(vaultKey);
    final tempDb = VaultDatabase(
      sqlCipherFileExecutor(paths.restoring, keyHex),
    );
    final templates = DriftTemplateRepository(tempDb);
    final newId = _ref.read(itemIdGeneratorProvider);
    final attachments = DriftAttachmentRepository(
      db: tempDb,
      cipher: _ref.read(attachmentCipherProvider),
      metaCipher: _ref.read(attachmentMetaCipherProvider),
      vaultKey: vaultKey.copy(),
      directory: paths.attachmentsRestoring,
      newId: newId,
    );
    final items = DriftItemRepository(
      db: tempDb,
      cipher: _ref.read(itemCipherProvider),
      vaultKey: vaultKey.copy(),
      templates: templates,
      newId: newId,
      onAttachmentsOrphaned: attachments.deleteFiles,
    );

    var added = 0;
    var updated = 0;
    var attachmentsAdded = 0;
    var tempClosed = false;
    try {
      await tempDb.customSelect('SELECT 1').get(); // create + seed

      final existingItems = <String, DateTime>{};
      final existingAttachments = <String>{};
      if (mode == RestoreMode.merge) {
        await _copyLiveVault(
          from: liveDb,
          to: tempDb,
          liveAttachments: paths.attachments,
          tempAttachments: paths.attachmentsRestoring,
          items: existingItems,
          attachmentIds: existingAttachments,
        );
      }

      final total =
          backup.preview.itemCount +
          backup.preview.trashedItemCount +
          backup.preview.attachmentBytes;
      var done = 0;
      void progress(int units) {
        done += units;
        if (total > 0) onProgress?.call((done / total).clamp(0, 1));
      }

      // Closed at attachmentEnd, or with an error in the catch below; the
      // lint can't follow closes inside the record callback.
      // ignore: close_sinks
      StreamController<List<int>>? current;
      Future<Attachment>? pending;
      try {
        await BackupReader(_sodium).read(
          backup.file,
          backup.key,
          onRecord: (r) async {
            switch (r.type) {
              case RecordType.template:
                await _putTemplate(tempDb, r.json);
              case RecordType.item:
                final item = BackupCodec.itemFrom(r.json);
                final existing = existingItems[item.id];
                if (existing == null) {
                  await items.putRestored(item);
                  added++;
                } else if (item.updatedAt.isAfter(existing)) {
                  await items.putRestored(item);
                  updated++;
                }
                progress(1);
              case RecordType.history:
                // Merged by id; the 3-version limit is applied at the end.
                await items.putRestoredVersion(BackupCodec.historyFrom(r.json));
              case RecordType.attachmentBegin:
                final a = BackupCodec.attachmentFrom(r.json);
                if (existingAttachments.contains(a.id)) return;
                // ignore: close_sinks (see `current` above)
                final controller = current = StreamController<List<int>>();
                final future = pending = attachments.add(
                  itemId: a.itemId,
                  name: a.name,
                  source: controller.stream,
                  id: a.id,
                  createdAt: a.createdAt,
                  current: a.isCurrent,
                );
                // Errors are collected at attachmentEnd.
                unawaited(future.then((_) {}, onError: (Object _) {}));
              case RecordType.attachmentData:
                current?.add(Uint8List.fromList(r.payload));
                progress(r.payload.length);
              case RecordType.attachmentEnd:
                final controller = current;
                if (controller == null) return;
                await controller.close();
                await pending;
                current = null;
                pending = null;
                attachmentsAdded++;
            }
          },
        );
      } catch (e) {
        // A damaged backup can stop mid-attachment. End that stream so its
        // encryption finishes (deleting its .part file and closing the file
        // handle, which would otherwise block cleanup on Windows).
        final open = current;
        if (open != null) {
          open.addError(e);
          await open.close();
          await pending?.then((_) {}, onError: (Object _) {});
        }
        rethrow;
      }
      // The reader only returns after the manifest checked out.
      // Merged vaults may now hold more than 3 versions of an item.
      await items.pruneAllHistory();
      await tempDb.close();
      tempClosed = true;

      if (!_ref.read(vaultControllerProvider).isUnlocked) {
        throw const VaultLockedException();
      }
      await _ref.read(vaultControllerProvider.notifier).rebuildSession(
        () async {
          await closeVaultDatabase(liveDb);
          await _swap(paths);
        },
      );
      onProgress?.call(1);
      return RestoreResult(
        itemsAdded: added,
        itemsUpdated: updated,
        attachmentsAdded: attachmentsAdded,
      );
    } catch (_) {
      if (!tempClosed) await tempDb.close();
      await _deleteRestoringFiles(paths);
      rethrow;
    } finally {
      items.dispose();
      attachments.dispose();
    }
  }

  /// Merge: copy the live vault's rows and encrypted files as-is (same
  /// vault key, so no re-encryption is needed).
  Future<void> _copyLiveVault({
    required VaultDatabase from,
    required VaultDatabase to,
    required Directory liveAttachments,
    required Directory tempAttachments,
    required Map<String, DateTime> items,
    required Set<String> attachmentIds,
  }) async {
    for (final t in await from.select(from.templatesTable).get()) {
      await to
          .into(to.templatesTable)
          .insert(t, mode: InsertMode.insertOrIgnore);
    }
    for (final row in await from.select(from.itemsTable).get()) {
      await to.into(to.itemsTable).insert(row);
      items[row.id] = row.updatedAt;
    }
    final rows = await from.select(from.attachmentsTable).get();
    if (rows.isNotEmpty) await tempAttachments.create(recursive: true);
    for (final row in rows) {
      final src = File('${liveAttachments.path}/${row.id}.bin');
      if (!src.existsSync()) continue; // already missing; nothing to keep
      await src.copy('${tempAttachments.path}/${row.id}.bin');
      await to.into(to.attachmentsTable).insert(row);
      attachmentIds.add(row.id);
    }
    // History rows are encrypted with the same vault key: copy as-is.
    for (final row in await from.select(from.itemHistoryTable).get()) {
      await to.into(to.itemHistoryTable).insert(row);
    }
    for (final row in await from.select(from.historyAttachmentsTable).get()) {
      await to.into(to.historyAttachmentsTable).insert(row);
    }
  }

  static Future<void> _putTemplate(
    VaultDatabase db,
    Map<String, Object?> json,
  ) async {
    final t = BackupCodec.templateFrom(json);
    final now = DateTime.now().toUtc();
    // Built-ins already exist (seeded); never let a backup overwrite them.
    await db
        .into(db.templatesTable)
        .insert(
          TemplatesTableCompanion.insert(
            id: t.id,
            name: t.name,
            icon: t.icon,
            fieldsJson: jsonEncode([for (final f in t.fields) f.toJson()]),
            isBuiltIn: t.isBuiltIn,
            sortOrder: t.sortOrder,
            createdAt: now,
            updatedAt: now,
          ),
          mode: InsertMode.insertOrIgnore,
        );
  }

  /// live → .bak, restoring → live (database and attachments folder), then
  /// delete the .bak copies. Rolls back the renames if a step fails.
  static Future<void> _swap(
    ({
      File db,
      File backup,
      File restoring,
      Directory attachments,
      Directory attachmentsBackup,
      Directory attachmentsRestoring,
    })
    f,
  ) async {
    final done = <(FileSystemEntity moved, String original)>[];
    Future<void> move(FileSystemEntity e, String to) async {
      final original = e.path;
      done.add((await e.rename(to), original));
    }

    try {
      if (f.db.existsSync()) await move(f.db, f.backup.path);
      await move(f.restoring, f.db.path);
      if (f.attachments.existsSync()) {
        await move(f.attachments, f.attachmentsBackup.path);
      }
      if (f.attachmentsRestoring.existsSync()) {
        await move(f.attachmentsRestoring, f.attachments.path);
      }
    } catch (_) {
      for (final (moved, original) in done.reversed) {
        try {
          await moved.rename(original);
        } on FileSystemException {
          // recoverInterruptedSwap() repairs this on the next open.
        }
      }
      rethrow;
    }
    for (final leftover in [f.backup, f.attachmentsBackup]) {
      try {
        if (leftover.existsSync()) await leftover.delete(recursive: true);
      } on FileSystemException {
        // Removed on the next open by recoverInterruptedSwap().
      }
    }
  }

  static Future<void> _deleteRestoringFiles(
    ({
      File db,
      File backup,
      File restoring,
      Directory attachments,
      Directory attachmentsBackup,
      Directory attachmentsRestoring,
    })
    f,
  ) async {
    try {
      if (f.restoring.existsSync()) await f.restoring.delete();
      if (f.attachmentsRestoring.existsSync()) {
        await f.attachmentsRestoring.delete(recursive: true);
      }
    } on FileSystemException {
      // Cleaned up on the next open.
    }
  }
}

/// "Now" for backup timestamps (overridable in tests).
final clockForBackupProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);

final backupServiceProvider = Provider<BackupService>(BackupService.new);

final backupDestinationProvider = Provider<BackupDestination>(
  (ref) => platformBackupDestination(),
);

final backupFilePickerProvider = Provider<BackupFilePicker>(
  (ref) => const SystemBackupFilePicker(),
);
