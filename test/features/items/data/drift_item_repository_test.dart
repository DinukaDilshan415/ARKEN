import 'dart:convert';
import 'dart:typed_data';

import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:sodium/sodium_sumo.dart';

import 'package:arken/core/crypto/crypto.dart';
import 'package:arken/core/database/sqlcipher_executor.dart';
import 'package:arken/core/database/vault_database.dart';
import 'package:arken/features/items/data/drift_item_repository.dart';
import 'package:arken/features/items/data/drift_template_repository.dart';
import 'package:arken/features/items/domain/item_repository.dart';
import 'package:arken/features/items/domain/vault_item.dart';

void main() {
  late SodiumSumo sodium;
  late VaultDatabase db;
  late SecureKey vaultKey;
  late DateTime now;
  late int nextId;

  setUpAll(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    sodium = await SodiumSumoInit.init();
  });

  setUp(() {
    db = VaultDatabase(
      sqlCipherMemoryExecutor(sodium.bin2hex(sodium.randombytes.buf(32))),
    );
    vaultKey = sodium.secureRandom(32);
    now = DateTime.utc(2026, 11, 28, 9);
    nextId = 0;
  });

  tearDown(() => db.close());

  DriftItemRepository repo({SecureKey? key}) => DriftItemRepository(
    db: db,
    cipher: ItemCipher(sodium),
    vaultKey: (key ?? vaultKey).copy(),
    templates: DriftTemplateRepository(db),
    newId: () => 'item-${nextId++}',
    clock: () => now,
  );

  const gmail = ItemContent(
    title: 'Gmail',
    fields: {'username': 'nimal@gmail.com', 'password': 'hunter2-secret'},
    tags: ['email'],
  );
  const visa = ItemContent(
    title: 'Visa',
    fields: {'cardNumber': '4111111111111111', 'cvv': '123'},
  );

  void tick() => now = now.add(const Duration(minutes: 1));

  group('create & read', () {
    test('create returns revision 1 with timestamps', () async {
      final r = repo();
      final item = await r.create(templateId: 'login', content: gmail);
      expect(item.id, 'item-0');
      expect(item.revision, 1);
      expect(item.createdAt, now);
      expect(item.updatedAt, now);
      expect(item.isDeleted, isFalse);
    });

    test('items round-trip through the database', () async {
      final created = await repo().create(templateId: 'login', content: gmail);
      // A fresh repository has no cache: this really decrypts from disk.
      final loaded = (await repo().getById(created.id))!;
      expect(loaded.title, 'Gmail');
      expect(loaded.content.fields, gmail.fields);
      expect(loaded.content.tags, ['email']);
      expect(loaded.templateId, 'login');
      expect(loaded.revision, 1);
      expect(loaded.createdAt, created.createdAt);
    });

    test('getById returns null for unknown ids', () async {
      expect(await repo().getById('nope'), isNull);
    });

    test('getAll is newest first and excludes trash', () async {
      final r = repo();
      final a = await r.create(templateId: 'login', content: gmail);
      tick();
      final b = await r.create(templateId: 'card', content: visa);
      tick();
      await r.delete(a.id);
      expect((await repo().getAll()).map((i) => i.id), [b.id]);
      expect((await repo().getAll(includeDeleted: true)).map((i) => i.id), [
        a.id,
        b.id,
      ]);
    });
  });

  group('encryption at rest', () {
    test('payload column holds ciphertext only', () async {
      await repo().create(templateId: 'login', content: gmail);
      final row = await db.select(db.itemsTable).getSingle();
      final raw = latin1.decode(row.payload);
      for (final secret in ['Gmail', 'nimal@gmail.com', 'hunter2-secret']) {
        expect(raw, isNot(contains(secret)));
      }
      expect(row.payload[0], EncryptedItem.formatVersion);
    });

    test('a different vault key cannot read the items', () async {
      await repo().create(templateId: 'login', content: gmail);
      final other = repo(key: sodium.secureRandom(32));
      expect(await other.getAll(), isEmpty);
      expect(other.corruptedItemIds, {'item-0'});
    });

    test('tampered payload is skipped, others still load', () async {
      final r = repo();
      final a = await r.create(templateId: 'login', content: gmail);
      final b = await r.create(templateId: 'card', content: visa);
      final row = await (db.select(
        db.itemsTable,
      )..where((t) => t.id.equals(a.id))).getSingle();
      final bad = Uint8List.fromList(row.payload)..[30] ^= 1;
      await (db.update(db.itemsTable)..where((t) => t.id.equals(a.id))).write(
        ItemsTableCompanion(payload: Value(bad)),
      );

      final fresh = repo();
      expect((await fresh.getAll()).map((i) => i.id), [b.id]);
      expect(fresh.corruptedItemIds, {a.id});
    });

    test(
      'payload copied to another row does not decrypt (id is bound)',
      () async {
        final r = repo();
        final a = await r.create(templateId: 'login', content: gmail);
        final b = await r.create(templateId: 'login', content: gmail);
        final rowA = await (db.select(
          db.itemsTable,
        )..where((t) => t.id.equals(a.id))).getSingle();
        await (db.update(db.itemsTable)..where((t) => t.id.equals(b.id))).write(
          ItemsTableCompanion(payload: Value(rowA.payload)),
        );

        final fresh = repo();
        expect((await fresh.getAll()).map((i) => i.id), [a.id]);
        expect(fresh.corruptedItemIds, {b.id});
      },
    );
  });

  group('update', () {
    test('bumps revision and updatedAt, keeps createdAt', () async {
      final r = repo();
      final item = await r.create(templateId: 'login', content: gmail);
      tick();
      final updated = await r.update(
        item,
        gmail.copyWith(title: 'Gmail (work)'),
      );
      expect(updated.revision, 2);
      expect(updated.createdAt, item.createdAt);
      expect(updated.updatedAt, now);

      final loaded = (await repo().getById(item.id))!;
      expect(loaded.title, 'Gmail (work)');
      expect(loaded.revision, 2);
    });

    test('re-encrypts with a fresh nonce', () async {
      final r = repo();
      final item = await r.create(templateId: 'login', content: gmail);
      final before = EncryptedItem.fromBytes(
        (await db.select(db.itemsTable).getSingle()).payload,
      );
      await r.update(item, gmail.copyWith(favorite: true));
      final after = EncryptedItem.fromBytes(
        (await db.select(db.itemsTable).getSingle()).payload,
      );
      expect(after.nonce, isNot(before.nonce));
    });

    test('saving identical content writes nothing', () async {
      final r = repo();
      final item = await r.create(templateId: 'login', content: gmail);
      final same = await r.update(item, gmail);
      expect(same.revision, 1);
      expect((await db.select(db.itemsTable).getSingle()).revision, 1);
    });

    test('stale revision is rejected', () async {
      final r = repo();
      final v1 = await r.create(templateId: 'login', content: gmail);
      await r.update(v1, gmail.copyWith(title: 'first'));
      await expectLater(
        r.update(v1, gmail.copyWith(title: 'second')),
        throwsA(
          isA<StaleItemException>()
              .having((e) => e.expected, 'expected', 1)
              .having((e) => e.actual, 'actual', 2),
        ),
      );
      expect((await repo().getById(v1.id))!.title, 'first');
    });

    test('concurrent writer from another repository is detected', () async {
      final r1 = repo();
      final r2 = repo();
      final item = await r1.create(templateId: 'login', content: gmail);
      final seenBy2 = (await r2.getById(item.id))!;
      await r1.update(item, gmail.copyWith(title: 'from r1'));
      await expectLater(
        r2.update(seenBy2, gmail.copyWith(title: 'from r2')),
        throwsA(isA<StaleItemException>()),
      );
    });

    test('unknown item and trashed item are rejected', () async {
      final r = repo();
      final item = await r.create(templateId: 'login', content: gmail);
      final ghost = VaultItem(
        id: 'ghost',
        templateId: 'login',
        content: gmail,
        revision: 1,
        createdAt: now,
        updatedAt: now,
      );
      await expectLater(
        r.update(ghost, gmail),
        throwsA(isA<ItemNotFoundException>()),
      );
      final trashed = await r.delete(item.id);
      await expectLater(
        r.update(trashed, gmail),
        throwsA(isA<ItemValidationException>()),
      );
    });
  });

  group('validation', () {
    test('unknown template', () async {
      await expectLater(
        repo().create(templateId: 'spaceship', content: gmail),
        throwsA(isA<ItemValidationException>()),
      );
    });

    test('blank title', () async {
      await expectLater(
        repo().create(
          templateId: 'login',
          content: const ItemContent(title: '  '),
        ),
        throwsA(isA<ItemValidationException>()),
      );
    });

    test('missing required fields are listed', () async {
      await expectLater(
        repo().create(
          templateId: 'card',
          content: const ItemContent(title: 'Card without number'),
        ),
        throwsA(
          isA<ItemValidationException>().having(
            (e) => e.missingFields,
            'missingFields',
            ['cardNumber'],
          ),
        ),
      );
      expect(await db.select(db.itemsTable).get(), isEmpty);
    });
  });

  group('trash', () {
    test('delete soft-deletes; restore brings it back', () async {
      final r = repo();
      final item = await r.create(templateId: 'login', content: gmail);
      tick();
      final deleted = await r.delete(item.id);
      expect(deleted.deletedAt, now);
      expect(deleted.revision, 2);
      expect(await db.select(db.itemsTable).get(), hasLength(1));

      expect((await repo().getTrash()).map((i) => i.id), [item.id]);
      expect(await repo().getAll(), isEmpty);

      tick();
      final restored = await r.restore(item.id);
      expect(restored.deletedAt, isNull);
      expect(restored.revision, 3);
      expect((await repo().getAll()).single.title, 'Gmail');
      expect(await repo().getTrash(), isEmpty);
    });

    test('delete and restore are idempotent', () async {
      final r = repo();
      final item = await r.create(templateId: 'login', content: gmail);
      final d1 = await r.delete(item.id);
      final d2 = await r.delete(item.id);
      expect(d2.revision, d1.revision);
      final r1 = await r.restore(item.id);
      final r2 = await r.restore(item.id);
      expect(r2.revision, r1.revision);
    });

    test('trash is most recently deleted first', () async {
      final r = repo();
      final a = await r.create(templateId: 'login', content: gmail);
      final b = await r.create(templateId: 'card', content: visa);
      await r.delete(b.id);
      tick();
      await r.delete(a.id);
      expect((await repo().getTrash()).map((i) => i.id), [a.id, b.id]);
    });

    test('purge removes the row for good', () async {
      final r = repo();
      final item = await r.create(templateId: 'login', content: gmail);
      await r.purge(item.id);
      expect(await db.select(db.itemsTable).get(), isEmpty);
      expect(await r.getById(item.id), isNull);
    });

    test('deleting an unknown item throws', () async {
      await expectLater(
        repo().delete('nope'),
        throwsA(isA<ItemNotFoundException>()),
      );
    });
  });

  group('search', () {
    test('searches decrypted content but not secrets', () async {
      final r = repo();
      await r.create(templateId: 'login', content: gmail);
      await r.create(templateId: 'card', content: visa);
      expect((await r.search('nimal')).map((i) => i.title), ['Gmail']);
      expect(await r.search('hunter2'), isEmpty);
      expect(await r.search('4111'), isEmpty);
      expect((await r.search('', templateId: 'card')).single.title, 'Visa');
    });

    test('sees writes immediately (cache stays coherent)', () async {
      final r = repo();
      expect(await r.search('proton'), isEmpty);
      final item = await r.create(
        templateId: 'note',
        content: const ItemContent(title: 'Gmail recovery codes'),
      );
      expect(await r.search('recovery'), hasLength(1));
      await r.update(item, const ItemContent(title: 'Proton recovery codes'));
      expect(await r.search('gmail'), isEmpty);
      expect(await r.search('proton'), hasLength(1));
      await r.delete(item.id);
      expect(await r.search('proton'), isEmpty);
    });
  });

  group('dispose (lock)', () {
    test('every operation fails afterwards', () async {
      final r = repo();
      final item = await r.create(templateId: 'login', content: gmail);
      r.dispose();
      await expectLater(r.getAll(), throwsA(isA<VaultLockedException>()));
      await expectLater(r.search('x'), throwsA(isA<VaultLockedException>()));
      await expectLater(
        r.create(templateId: 'login', content: gmail),
        throwsA(isA<VaultLockedException>()),
      );
      await expectLater(
        r.update(item, gmail),
        throwsA(isA<VaultLockedException>()),
      );
    });

    test(
      'a lock during a load aborts it instead of using a freed key',
      () async {
        await repo().create(templateId: 'login', content: gmail);
        final r = repo();
        final pending = r.getAll(); // awaits the database first
        r.dispose();
        await expectLater(pending, throwsA(isA<VaultLockedException>()));
      },
    );
  });
}
