import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:arken/core/database/vault_database_opener.dart';
import 'package:arken/features/auth/presentation/controllers/vault_controller.dart';
import 'package:arken/features/backup/data/backup_files.dart';
import 'package:arken/features/backup/data/backup_service.dart';
import 'package:arken/features/backup/domain/backup_models.dart';
import 'package:arken/features/items/data/item_providers.dart';
import 'package:arken/features/items/domain/vault_item.dart';
import 'package:arken/features/settings/presentation/controllers/settings_controller.dart';

import '../../helpers/test_env.dart';

const _master = 'Coffee at 7am, always!';
const _backupPw = 'Separate backup pass 42!';

final _pdf = Uint8List.fromList(utf8.encode('%PDF passport scan ' * 8000));

void main() {
  late TestEnv source;
  late ProviderContainer src;

  Future<String> idOf(ProviderContainer c, String title) async =>
      (await c.read(itemRepositoryProvider).getAll(includeDeleted: true))
          .firstWhere((i) => i.title == title)
          .id;

  setUp(() async {
    source = await TestEnv.create();
    src = await source.unlockedWith([
      (
        'login',
        const ItemContent(
          title: 'Gmail',
          fields: {'username': 'kasun', 'password': 'Pw-gmail'},
        ),
      ),
      (
        'identity',
        const ItemContent(
          title: 'Passport',
          fields: {'documentNumber': 'N1234567'},
        ),
      ),
      ('note', const ItemContent(title: 'Trashed note')),
    ], password: _master);
    final passport = await idOf(src, 'Passport');
    await src
        .read(attachmentRepositoryProvider)
        .add(itemId: passport, name: 'scan.pdf', source: Stream.value(_pdf));
    await src
        .read(itemRepositoryProvider)
        .delete(await idOf(src, 'Trashed note'));
  });
  tearDown(() => source.dispose());

  Future<File> export(
    ProviderContainer c,
    Directory out, {
    BackupPasswordKind kind = BackupPasswordKind.separate,
    String password = _backupPw,
  }) async {
    final result = await c
        .read(backupServiceProvider)
        .export(
          kind: kind,
          password: password,
          destination: FolderDestination(out),
        );
    return File('${out.path}/${result!.fileName}');
  }

  Directory outDir(TestEnv env) => Directory('${env.directory.path}/exports');

  group('export', () {
    test('writes one .arken file (no .tmp) and records the time', () async {
      final before = DateTime.now();
      final file = await export(src, outDir(source));
      expect(file.existsSync(), isTrue);
      expect(file.path, endsWith('.arken'));
      expect(outDir(source).listSync().map((e) => e.uri.pathSegments.last), [
        file.uri.pathSegments.last,
      ]);
      final last = src.read(settingsControllerProvider).lastBackupAt!;
      expect(last.isBefore(before), isFalse);
    });

    test('master-password backup checks the password first', () async {
      await expectLater(
        export(
          src,
          outDir(source),
          kind: BackupPasswordKind.master,
          password: 'not my master',
        ),
        throwsA(isA<WrongMasterPasswordException>()),
      );
      expect(outDir(source).existsSync(), isFalse);

      final file = await export(
        src,
        outDir(source),
        kind: BackupPasswordKind.master,
        password: _master,
      );
      final verified = await src
          .read(backupServiceProvider)
          .verify(file, _master);
      expect(verified.preview.passwordKind, BackupPasswordKind.master);
      verified.dispose();
    });

    test('cancelled destination writes nothing', () async {
      final result = await src
          .read(backupServiceProvider)
          .export(
            kind: BackupPasswordKind.separate,
            password: _backupPw,
            destination: _Cancelling(),
          );
      expect(result, isNull);
      expect(src.read(settingsControllerProvider).lastBackupAt, isNull);
    });
  });

  group('verify (preview)', () {
    test('reports counts, categories and platform', () async {
      final file = await export(src, outDir(source));
      final v = await src.read(backupServiceProvider).verify(file, _backupPw);
      expect(v.preview.itemCount, 2);
      expect(v.preview.trashedItemCount, 1);
      expect(v.preview.attachmentCount, 1);
      expect(v.preview.attachmentBytes, _pdf.length);
      expect(v.preview.categoryCount, 2); // Passwords, Identity
      expect(v.preview.platform, Platform.operatingSystem);
      expect(v.preview.passwordKind, BackupPasswordKind.separate);
      v.dispose();
    });

    test('wrong password', () async {
      final file = await export(src, outDir(source));
      await expectLater(
        src.read(backupServiceProvider).verify(file, 'nope nope nope'),
        throwsA(isA<BackupWrongPasswordException>()),
      );
    });

    test('truncated file', () async {
      final file = await export(src, outDir(source));
      final bytes = file.readAsBytesSync();
      file.writeAsBytesSync(bytes.sublist(0, bytes.length - 100));
      await expectLater(
        src.read(backupServiceProvider).verify(file, _backupPw),
        throwsA(isA<BackupCorruptException>()),
      );
    });

    test('not a backup', () async {
      final f = File('${source.directory.path}/photo.png')
        ..writeAsBytesSync(List.filled(100, 7));
      await expectLater(
        src.read(backupServiceProvider).verify(f, _backupPw),
        throwsA(isA<BackupFormatException>()),
      );
    });
  });

  group('restore', () {
    late TestEnv target;
    late ProviderContainer dst;
    late File backup;

    setUp(() async {
      backup = await export(src, outDir(source));
      target = await TestEnv.create();
      dst = await target.unlockedWith([
        (
          'login',
          const ItemContent(
            title: 'Netflix',
            fields: {'username': 'family', 'password': 'Pw-netflix'},
          ),
        ),
      ]);
    });
    tearDown(() => target.dispose());

    Future<RestoreResult> restore(RestoreMode mode) async {
      final service = dst.read(backupServiceProvider);
      final v = await service.verify(backup, _backupPw);
      try {
        return await service.restore(v, mode);
      } finally {
        v.dispose();
      }
    }

    Future<List<VaultItem>> all(ProviderContainer c) =>
        c.read(itemRepositoryProvider).getAll(includeDeleted: true);

    test(
      'round-trip: Replace into another vault reproduces it exactly',
      () async {
        final result = await restore(RestoreMode.replace);
        expect(result.itemsAdded, 3);
        expect(result.attachmentsAdded, 1);

        final original = {for (final i in await all(src)) i.id: i};
        final restored = {for (final i in await all(dst)) i.id: i};
        expect(restored.keys.toSet(), original.keys.toSet());
        for (final id in original.keys) {
          final a = original[id]!;
          final b = restored[id]!;
          expect(b.title, a.title);
          expect(b.content.fields, a.content.fields);
          expect(b.revision, a.revision);
          expect(b.createdAt.isAtSameMomentAs(a.createdAt), isTrue);
          expect(b.updatedAt.isAtSameMomentAs(a.updatedAt), isTrue);
          expect(b.isDeleted, a.isDeleted);
        }
        expect(restored.values.any((i) => i.title == 'Netflix'), isFalse);

        final passport = await idOf(dst, 'Passport');
        final atts = await dst
            .read(attachmentRepositoryProvider)
            .listForItem(passport);
        expect(atts.single.name, 'scan.pdf');
        final bytes = await dst
            .read(attachmentRepositoryProvider)
            .open(atts.single.id);
        expect(bytes, _pdf);
      },
    );

    test('restored data is encrypted with the target vault key', () async {
      await restore(RestoreMode.replace);
      // The source vault key can't open the target's database file.
      final meta = dst.read(vaultControllerProvider).meta!;
      final file = vaultDatabaseFile(target.directory, meta.vaultId);
      expect(file.existsSync(), isTrue);
      expect(
        latin1.decode(file.readAsBytesSync()),
        isNot(contains('Pw-gmail')),
      );
    });

    test('Merge keeps existing items and adds the backup', () async {
      final result = await restore(RestoreMode.merge);
      expect(result.itemsAdded, 3);
      final titles = (await all(dst)).map((i) => i.title).toSet();
      expect(titles, {'Netflix', 'Gmail', 'Passport', 'Trashed note'});
    });

    test('Merge keeps the newer version of an item', () async {
      // Restore once so both vaults share ids, then diverge.
      await restore(RestoreMode.replace);
      final gmailId = await idOf(dst, 'Gmail');
      final repo = dst.read(itemRepositoryProvider);
      final gmail = (await repo.getById(gmailId))!;
      await repo.update(gmail, gmail.content.copyWith(title: 'Gmail (newer)'));
      final passportId = await idOf(dst, 'Passport');
      final passport = (await repo.getById(passportId))!;

      // Source edits Passport later than the target's copy.
      await Future<void>.delayed(const Duration(milliseconds: 20));
      final srcRepo = src.read(itemRepositoryProvider);
      final srcPassport = (await srcRepo.getById(passportId))!;
      await srcRepo.update(
        srcPassport,
        srcPassport.content.copyWith(title: 'Passport (renewed)'),
      );
      backup = await export(src, Directory('${source.directory.path}/e2'));

      final result = await restore(RestoreMode.merge);
      expect(result.itemsUpdated, 1);
      final byId = {for (final i in await all(dst)) i.id: i};
      expect(byId[gmailId]!.title, 'Gmail (newer)'); // target was newer
      expect(byId[passportId]!.title, 'Passport (renewed)'); // backup newer
      expect(passport.title, 'Passport');
      // Attachment was kept (not duplicated).
      final atts = await dst
          .read(attachmentRepositoryProvider)
          .listForItem(passportId);
      expect(atts, hasLength(1));
    });

    test('the session reopens on the swapped database', () async {
      final before = dst.read(vaultControllerProvider).sessionId;
      await restore(RestoreMode.replace);
      final state = dst.read(vaultControllerProvider);
      expect(state.isUnlocked, isTrue);
      expect(state.sessionId, isNot(before));
      final f = vaultSwapPaths(target.directory, state.meta!.vaultId);
      expect(f.restoring.existsSync(), isFalse);
      expect(f.backup.existsSync(), isFalse);
      expect(f.attachmentsBackup.existsSync(), isFalse);
    });

    test('a backup cut off mid-attachment fails cleanly', () async {
      final service = dst.read(backupServiceProvider);
      final v = await service.verify(backup, _backupPw);
      // The PDF is most of the file: cutting at 60% lands inside it.
      final bytes = backup.readAsBytesSync();
      backup.writeAsBytesSync(bytes.sublist(0, bytes.length * 6 ~/ 10));
      await expectLater(
        service.restore(v, RestoreMode.replace),
        throwsA(isA<BackupCorruptException>()),
      );
      v.dispose();
      final f = vaultSwapPaths(
        target.directory,
        dst.read(vaultControllerProvider).meta!.vaultId,
      );
      // The half-written attachment was closed and removed (an open
      // handle would have blocked this on Windows).
      expect(f.attachmentsRestoring.existsSync(), isFalse);
      expect(f.restoring.existsSync(), isFalse);
      expect((await all(dst)).single.title, 'Netflix');
    });

    test('a damaged backup changes nothing and leaves no temp files', () async {
      final service = dst.read(backupServiceProvider);
      final v = await service.verify(backup, _backupPw);
      final bytes = backup.readAsBytesSync();
      backup.writeAsBytesSync(bytes.sublist(0, bytes.length - 30));
      await expectLater(
        service.restore(v, RestoreMode.replace),
        throwsA(isA<BackupCorruptException>()),
      );
      v.dispose();
      expect((await all(dst)).single.title, 'Netflix');
      final f = vaultSwapPaths(
        target.directory,
        dst.read(vaultControllerProvider).meta!.vaultId,
      );
      expect(f.restoring.existsSync(), isFalse);
      expect(f.attachmentsRestoring.existsSync(), isFalse);
    });
  });

  test('an interrupted swap is repaired on the next open', () async {
    final meta = src.read(vaultControllerProvider).meta!;
    final f = vaultSwapPaths(source.directory, meta.vaultId);
    src.read(vaultControllerProvider.notifier).lock();
    await Future<void>.delayed(const Duration(milliseconds: 100));

    // Simulate a crash after "live → .bak" but before the new file moved in.
    f.db.renameSync(f.backup.path);
    f.restoring.writeAsStringSync('half-written');
    expect(f.db.existsSync(), isFalse);

    await src
        .read(vaultControllerProvider.notifier)
        .unlockWithPassword(_master);
    expect((await src.read(itemRepositoryProvider).getAll()), hasLength(2));
    expect(f.backup.existsSync(), isFalse);
    expect(f.restoring.existsSync(), isFalse);
  });
}

class _Cancelling implements BackupDestination {
  @override
  Future<File?> chooseFile(String suggestedName) async => null;

  @override
  Future<String?> finish(File file) async => null;
}
