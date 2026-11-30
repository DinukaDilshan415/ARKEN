import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show Variable, driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:sodium/sodium_sumo.dart';

import 'package:arken/core/crypto/crypto.dart';
import 'package:arken/core/database/sqlcipher_executor.dart';
import 'package:arken/core/database/vault_database.dart';
import 'package:arken/features/items/data/drift_attachment_repository.dart';
import 'package:arken/features/items/data/drift_item_repository.dart';
import 'package:arken/features/items/data/drift_template_repository.dart';
import 'package:arken/features/items/domain/item_history.dart';
import 'package:arken/features/items/domain/item_repository.dart';
import 'package:arken/features/items/domain/vault_item.dart';

void main() {
  late SodiumSumo sodium;
  late VaultDatabase db;
  late SecureKey vaultKey;
  late Directory dir;
  late DateTime now;
  late int nextId;
  late DriftItemRepository items;
  late DriftAttachmentRepository files;

  setUpAll(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    sodium = await SodiumSumoInit.init();
  });

  DriftAttachmentRepository attachmentRepo() => DriftAttachmentRepository(
    db: db,
    cipher: AttachmentCipher(sodium),
    metaCipher: ItemCipher(sodium, context: ItemCipher.attachmentMetaContext),
    vaultKey: vaultKey.copy(),
    directory: Directory('${dir.path}/attachments'),
    newId: () => 'att-${nextId++}',
    clock: () => now,
  );

  DriftItemRepository itemRepo() => DriftItemRepository(
    db: db,
    cipher: ItemCipher(sodium),
    vaultKey: vaultKey.copy(),
    templates: DriftTemplateRepository(db),
    newId: () => 'id-${nextId++}',
    clock: () => now,
    beforePurge: files.deleteAllForItem,
    onAttachmentsOrphaned: files.deleteFiles,
  );

  void openDb({File? file}) {
    final key = sodium.bin2hex(sodium.randombytes.buf(32));
    db = VaultDatabase(
      file == null
          ? sqlCipherMemoryExecutor(key)
          : sqlCipherFileExecutor(file, key),
    );
    files = attachmentRepo();
    items = itemRepo();
  }

  setUp(() {
    dir = Directory.systemTemp.createTempSync('arken_history_');
    vaultKey = sodium.secureRandom(32);
    now = DateTime.utc(2026, 11, 21, 21, 40);
    nextId = 0;
    openDb();
  });

  tearDown(() async {
    items.dispose();
    files.dispose();
    await db.close();
    vaultKey.dispose();
    try {
      dir.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows may still hold a handle briefly.
    }
  });

  void tick() => now = now.add(const Duration(minutes: 1));

  const login = ItemContent(
    title: 'Gmail',
    fields: {'username': 'kasun@gmail.com', 'password': 'Old-Secret-111'},
    notes: 'Recovery phone ends in 4521',
  );

  /// Saves [content] over the current version of [id].
  Future<VaultItem> edit(
    String id,
    ItemContent Function(ItemContent) change, {
    List<String> add = const [],
    List<String> remove = const [],
  }) async {
    tick();
    final current = (await items.getById(id))!;
    return items.updateItem(
      current,
      change(current.content),
      addAttachmentIds: add,
      removeAttachmentIds: remove,
    );
  }

  Future<String> stageFile(String itemId, String name, String body) async =>
      (await files.add(
        itemId: itemId,
        name: name,
        source: Stream.value(utf8.encode(body)),
        current: false,
      )).id;

  File fileOf(String attachmentId) =>
      File('${dir.path}/attachments/$attachmentId.bin');

  Future<int> historyRows() async =>
      (await db.select(db.itemHistoryTable).get()).length;

  group('recording versions', () {
    test('an edit stores exactly one version with the old values', () async {
      final item = await items.create(templateId: 'login', content: login);
      await edit(
        item.id,
        (c) => c.copyWith(fields: {...c.fields, 'password': 'New-Secret-222'}),
      );

      final history = await items.history(item.id);
      expect(history, hasLength(1));
      final v = history.single;
      expect(v.versionNumber, 1);
      expect(v.content.title, 'Gmail');
      expect(v.content.fields['password'], 'Old-Secret-111');
      expect(v.content.notes, login.notes);
      expect(v.changedFields, ['Password']);
      expect(v.createdAt, now);
      expect(
        (await items.getById(item.id))!.content.fields['password'],
        'New-Secret-222',
      );
    });

    test('changed field labels follow the template', () async {
      final item = await items.create(templateId: 'login', content: login);
      await edit(
        item.id,
        (c) => c.copyWith(
          title: 'Google',
          fields: {...c.fields, 'username': 'kasun@example.com'},
          notes: 'New notes',
        ),
      );
      expect((await items.history(item.id)).single.changedFields, [
        'Title',
        'Username or email',
        'Notes',
      ]);
    });

    test('creating an item records no history', () async {
      final item = await items.create(templateId: 'login', content: login);
      expect(await items.history(item.id), isEmpty);
      expect(await historyRows(), 0);
    });

    test('saving without changes records nothing', () async {
      final item = await items.create(templateId: 'login', content: login);
      final same = await items.updateItem(item, login);
      expect(same.revision, item.revision);
      expect(await items.history(item.id), isEmpty);

      // Re-typing the same values (a new but equal object) is no change.
      await edit(item.id, (c) => c.copyWith(fields: Map.of(c.fields)));
      expect(await historyRows(), 0);
    });

    test('starring an item is not a new version', () async {
      final item = await items.create(templateId: 'login', content: login);
      final starred = await edit(item.id, (c) => c.copyWith(favorite: true));
      expect(starred.content.favorite, isTrue);
      expect(starred.revision, 2);
      expect(await historyRows(), 0);
    });

    test('five edits keep only the newest three versions', () async {
      final item = await items.create(templateId: 'login', content: login);
      for (var i = 1; i <= 5; i++) {
        await edit(
          item.id,
          (c) => c.copyWith(fields: {...c.fields, 'password': 'pw-$i'}),
        );
      }
      final history = await items.history(item.id);
      expect([for (final v in history) v.versionNumber], [5, 4, 3]);
      // Version 5 holds the value before the fifth edit.
      expect(history.first.content.fields['password'], 'pw-4');
      expect(history.last.content.fields['password'], 'pw-2');
      expect(await historyRows(), ItemHistory.maxVersions);
    });

    test('versions of different items are independent', () async {
      final a = await items.create(templateId: 'login', content: login);
      final b = await items.create(templateId: 'note', content: login);
      await edit(a.id, (c) => c.copyWith(title: 'A1'));
      await edit(b.id, (c) => c.copyWith(title: 'B1'));
      await edit(b.id, (c) => c.copyWith(title: 'B2'));
      expect(await items.history(a.id), hasLength(1));
      expect(await items.history(b.id), hasLength(2));
    });

    test('a stale save is rejected and records nothing', () async {
      final item = await items.create(templateId: 'login', content: login);
      await items.updateItem(item, login.copyWith(title: 'first'));
      await expectLater(
        items.updateItem(item, login.copyWith(title: 'second')),
        throwsA(isA<StaleItemException>()),
      );
      expect(await items.history(item.id), hasLength(1));
    });
  });

  group('restore, delete and clear', () {
    test('restoring moves the current version into history', () async {
      final item = await items.create(templateId: 'login', content: login);
      for (var i = 1; i <= 3; i++) {
        await edit(
          item.id,
          (c) => c.copyWith(fields: {...c.fields, 'password': 'pw-$i'}),
        );
      }
      // History: v3 (pw-2), v2 (pw-1), v1 (Old-Secret-111).
      final oldest = (await items.history(item.id)).last;
      expect(oldest.content.fields['password'], 'Old-Secret-111');

      tick();
      final current = (await items.getById(item.id))!;
      final restored = await items.restoreVersion(current, oldest.id);
      expect(restored.content.fields['password'], 'Old-Secret-111');
      expect(restored.revision, current.revision + 1);

      final history = await items.history(item.id);
      expect(history, hasLength(ItemHistory.maxVersions));
      // The version that was current (pw-3) is now the newest entry.
      expect(history.first.content.fields['password'], 'pw-3');
      expect(history.first.versionNumber, 4);
      expect(history.first.changedFields, ['Password']);
      // v1 was the oldest and got pruned by the limit.
      expect(history.map((v) => v.versionNumber), [4, 3, 2]);
    });

    test('restore keeps the current favourite flag', () async {
      final item = await items.create(templateId: 'login', content: login);
      await edit(item.id, (c) => c.copyWith(title: 'Renamed'));
      await edit(item.id, (c) => c.copyWith(favorite: true));
      final version = (await items.history(item.id)).single;
      final restored = await items.restoreVersion(
        (await items.getById(item.id))!,
        version.id,
      );
      expect(restored.content.title, 'Gmail');
      expect(restored.content.favorite, isTrue);
    });

    test('deleting one version and clearing all', () async {
      final item = await items.create(templateId: 'login', content: login);
      await edit(item.id, (c) => c.copyWith(title: 'One'));
      await edit(item.id, (c) => c.copyWith(title: 'Two'));
      final history = await items.history(item.id);

      await items.deleteVersion(history.first.id);
      expect((await items.history(item.id)).map((v) => v.id), [
        history.last.id,
      ]);

      await items.clearHistory(item.id);
      expect(await items.history(item.id), isEmpty);
      expect((await items.getById(item.id))!.title, 'Two');
    });

    test('version numbers keep counting after pruning', () async {
      final item = await items.create(templateId: 'login', content: login);
      for (var i = 0; i < 4; i++) {
        await edit(item.id, (c) => c.copyWith(title: 'T$i'));
      }
      expect((await items.history(item.id)).first.versionNumber, 4);
    });
  });

  group('attachments', () {
    test('a replaced file stays readable through its version', () async {
      final item = await items.create(templateId: 'document', content: login);
      final v1 = (await files.add(
        itemId: item.id,
        name: 'Resume.pdf',
        source: Stream.value(utf8.encode('%PDF old resume')),
      )).id;

      // Replace Resume.pdf with a new file in one save.
      final v2 = await stageFile(item.id, 'Resume-2026.pdf', '%PDF new');
      expect(await files.listForItem(item.id), hasLength(1), reason: 'staged');
      await edit(item.id, (c) => c, add: [v2], remove: [v1]);

      expect((await files.listForItem(item.id)).map((a) => a.id), [v2]);
      final version = (await items.history(item.id)).single;
      expect(version.attachmentIds, {v1});
      expect(version.changedFields, ['Attachments']);
      expect(fileOf(v1).existsSync(), isTrue);
      expect(utf8.decode(await files.open(v1)), '%PDF old resume');
      expect((await files.listByIds({v1})).single.name, 'Resume.pdf');
    });

    test('pruning deletes orphaned files; shared files survive', () async {
      final item = await items.create(templateId: 'document', content: login);
      final shared = (await files.add(
        itemId: item.id,
        name: 'photo.png',
        source: Stream.value([1, 2, 3]),
      )).id;
      final old = (await files.add(
        itemId: item.id,
        name: 'Resume.pdf',
        source: Stream.value(utf8.encode('%PDF v1')),
      )).id;

      // Edit 1 removes Resume.pdf; it lives on only in version 1.
      await edit(item.id, (c) => c.copyWith(title: 'E1'), remove: [old]);
      expect(fileOf(old).existsSync(), isTrue);

      // Three more edits push version 1 out of the limit.
      for (var i = 2; i <= 4; i++) {
        await edit(item.id, (c) => c.copyWith(title: 'E$i'));
      }
      expect(await items.history(item.id), hasLength(3));
      expect(
        fileOf(old).existsSync(),
        isFalse,
        reason: 'no item or version references it any more',
      );
      expect(
        await db.select(db.attachmentsTable).get(),
        hasLength(1),
        reason: 'its row is gone too',
      );
      // photo.png is current and in every version: untouched.
      expect(fileOf(shared).existsSync(), isTrue);
      expect(await files.open(shared), [1, 2, 3]);
    });

    test('a file kept by two versions survives deleting one', () async {
      final item = await items.create(templateId: 'document', content: login);
      final pdf = (await files.add(
        itemId: item.id,
        name: 'a.pdf',
        source: Stream.value(utf8.encode('%PDF')),
      )).id;
      await edit(item.id, (c) => c.copyWith(title: 'E1'));
      await edit(item.id, (c) => c.copyWith(title: 'E2'), remove: [pdf]);
      final history = await items.history(item.id);
      expect(history.every((v) => v.attachmentIds.contains(pdf)), isTrue);

      await items.deleteVersion(history.first.id);
      expect(fileOf(pdf).existsSync(), isTrue, reason: 'still in version 1');
      await items.deleteVersion(history.last.id);
      expect(fileOf(pdf).existsSync(), isFalse);
    });

    test('restoring a version brings its files back', () async {
      final item = await items.create(templateId: 'document', content: login);
      final pdf = (await files.add(
        itemId: item.id,
        name: 'a.pdf',
        source: Stream.value(utf8.encode('%PDF')),
      )).id;
      await edit(item.id, (c) => c, remove: [pdf]);
      expect(await files.listForItem(item.id), isEmpty);

      final version = (await items.history(item.id)).single;
      await items.restoreVersion((await items.getById(item.id))!, version.id);
      expect((await files.listForItem(item.id)).map((a) => a.id), [pdf]);
      // The version without the file is now in history.
      expect((await items.history(item.id)).first.attachmentIds, isEmpty);
    });

    test('purging an item deletes its history and every file', () async {
      final item = await items.create(templateId: 'document', content: login);
      final pdf = (await files.add(
        itemId: item.id,
        name: 'a.pdf',
        source: Stream.value(utf8.encode('%PDF')),
      )).id;
      final next = await stageFile(item.id, 'b.pdf', '%PDF b');
      await edit(item.id, (c) => c, add: [next], remove: [pdf]);
      expect(await historyRows(), 1);

      await items.delete(item.id);
      await items.purge(item.id);
      expect(await historyRows(), 0);
      expect(await db.select(db.historyAttachmentsTable).get(), isEmpty);
      expect(await db.select(db.attachmentsTable).get(), isEmpty);
      expect(fileOf(pdf).existsSync(), isFalse);
      expect(fileOf(next).existsSync(), isFalse);
    });
  });

  group('encryption', () {
    test('history rows hold no plaintext', () async {
      final item = await items.create(
        templateId: 'login',
        content: const ItemContent(
          title: 'TopSecretTitle',
          fields: {'username': 'kasun', 'password': 'PlaintextPw-999'},
          notes: 'PrivateNote',
        ),
      );
      await edit(
        item.id,
        (c) => c.copyWith(fields: {...c.fields, 'password': 'Other-000'}),
      );
      final row = await db.select(db.itemHistoryTable).getSingle();
      for (final blob in [row.payload, row.changedFields]) {
        final text = latin1.decode(blob, allowInvalid: true);
        for (final secret in [
          'TopSecretTitle',
          'PlaintextPw-999',
          'PrivateNote',
          'Password',
        ]) {
          expect(text, isNot(contains(secret)));
        }
      }
    });

    test('history is bound to its own context and id', () async {
      final item = await items.create(templateId: 'login', content: login);
      await edit(item.id, (c) => c.copyWith(title: 'x'));
      final row = await db.select(db.itemHistoryTable).getSingle();
      final blob = EncryptedItem.fromBytes(row.payload);

      final history = ItemCipher(sodium, context: ItemCipher.historyContext);
      expect(
        history.decrypt(item: blob, itemId: row.id, vaultKey: vaultKey),
        isA<Map<String, Object?>>(),
      );
      // Not decryptable as an item, nor under another history id.
      expect(
        () =>
            ItemCipher(sodium)
                .decrypt(item: blob, itemId: row.id, vaultKey: vaultKey),
        throwsA(isA<DecryptionFailedException>()),
      );
      expect(
        () => history.decrypt(item: blob, itemId: 'other', vaultKey: vaultKey),
        throwsA(isA<DecryptionFailedException>()),
      );
    });

    test('the database file contains no plaintext history', () async {
      items.dispose();
      files.dispose();
      await db.close();
      final file = File('${dir.path}/vault.db');
      openDb(file: file);

      final item = await items.create(
        templateId: 'login',
        content: login.copyWith(title: 'FindMeTitle'),
      );
      await edit(item.id, (c) => c.copyWith(title: 'Renamed'));
      expect(await historyRows(), 1);
      items.dispose();
      files.dispose();
      await db.close();

      final bytes = file.readAsBytesSync();
      final text = latin1.decode(bytes, allowInvalid: true);
      for (final s in ['FindMeTitle', 'Old-Secret-111', 'kasun@gmail.com']) {
        expect(text, isNot(contains(s)));
      }
      openDb(); // for tearDown
    });

    test('a tampered history entry is skipped, not fatal', () async {
      final item = await items.create(templateId: 'login', content: login);
      await edit(item.id, (c) => c.copyWith(title: 'one'));
      await edit(item.id, (c) => c.copyWith(title: 'two'));
      final rows = await db.select(db.itemHistoryTable).get();
      final bad = Uint8List.fromList(rows.first.payload)..[30] ^= 1;
      await (db.update(
        db.itemHistoryTable,
      )..where((t) => t.id.equals(rows.first.id))).write(
        ItemHistoryTableCompanion.custom(payload: Variable.withBlob(bad)),
      );
      expect(await items.history(item.id), hasLength(1));
    });
  });

  group('ItemHistory rules', () {
    test('sameContent ignores the favourite flag only', () {
      expect(
        ItemHistory.sameContent(login, login.copyWith(favorite: true)),
        isTrue,
      );
      expect(
        ItemHistory.sameContent(login, login.copyWith(notes: 'x')),
        isFalse,
      );
      expect(
        ItemHistory.sameContent(login, login.copyWith(tags: ['a'])),
        isFalse,
      );
      // An empty value and a missing one are the same.
      expect(
        ItemHistory.sameContent(
          login,
          login.copyWith(fields: {...login.fields, 'website': ''}),
        ),
        isTrue,
      );
    });
  });
}
