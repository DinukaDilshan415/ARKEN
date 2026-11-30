import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:sodium/sodium_sumo.dart';

import 'package:arken/core/database/sqlcipher_executor.dart';
import 'package:arken/core/database/vault_database.dart';
import 'package:arken/core/database/vault_database_opener.dart';
import 'package:arken/features/items/data/built_in_templates.dart';

void main() {
  late SodiumSumo sodium;
  late Directory dir;
  const vaultId = '0123456789abcdef0123456789abcdef';

  setUpAll(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    sodium = await SodiumSumoInit.init();
  });
  setUp(() => dir = Directory.systemTemp.createTempSync('arken_db_'));
  tearDown(() {
    try {
      dir.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows may still hold the file briefly.
    }
  });

  String randomKeyHex() => sodium.bin2hex(sodium.randombytes.buf(32));

  VaultDatabase open(String keyHex) =>
      openVaultDatabase(directory: dir, vaultId: vaultId, keyHex: keyHex);

  group('SQLCipher at rest', () {
    test('file is encrypted: no SQLite header, no plaintext', () async {
      final db = open(randomKeyHex());
      await db.customStatement(
        'CREATE TABLE probe (v TEXT); '
        "INSERT INTO probe VALUES ('MARKER-plaintext-should-not-appear');",
      );
      await db.close();

      final bytes = vaultDatabaseFile(dir, vaultId).readAsBytesSync();
      expect(bytes.length, greaterThan(0));
      expect(latin1.decode(bytes.sublist(0, 15)), isNot('SQLite format 3'));
      final text = latin1.decode(bytes);
      expect(text, isNot(contains('MARKER-plaintext')));
      expect(text, isNot(contains('ID / Passport')));
      expect(text, isNot(contains('templates')));
    });

    test('reopens with the same key, not with a different one', () async {
      final key = randomKeyHex();
      var db = open(key);
      expect(await db.select(db.templatesTable).get(), isNotEmpty);
      await db.close();

      final wrong = open(randomKeyHex());
      await expectLater(
        wrong.select(wrong.templatesTable).get(),
        throwsA(anything),
      );
      await wrong.close();

      db = open(key);
      expect(
        await db.select(db.templatesTable).get(),
        hasLength(BuiltInTemplates.all.length),
      );
      await db.close();
    });

    test('rejects malformed keys and vault ids', () {
      expect(
        () =>
            VaultDatabase(sqlCipherMemoryExecutor('nothex'))
                .customSelect('SELECT 1')
                .get(),
        throwsA(anything),
      );
      expect(() => vaultDatabaseFile(dir, '../escape'), throwsArgumentError);
    });

    test('foreign keys are enforced', () async {
      final db = VaultDatabase(sqlCipherMemoryExecutor(randomKeyHex()));
      await expectLater(
        db.customStatement(
          'INSERT INTO items (id, template_id, payload, revision, created_at, '
          "updated_at) VALUES ('x', 'no-such-template', x'00', 1, '', '')",
        ),
        throwsA(anything),
      );
      await db.close();
    });
  });

  group('built-in templates', () {
    late VaultDatabase db;
    setUp(() => db = VaultDatabase(sqlCipherMemoryExecutor(randomKeyHex())));
    tearDown(() => db.close());

    test('are seeded on first open, in order', () async {
      final rows = await (db.select(
        db.templatesTable,
      )..orderBy([(t) => OrderingTerm.asc(t.sortOrder)])).get();
      expect(rows.map((r) => r.name), BuiltInTemplates.all.map((t) => t.name));
      expect(rows.every((r) => r.isBuiltIn), isTrue);
    });

    test('seeding is idempotent and keeps createdAt', () async {
      final before = await db.select(db.templatesTable).get();
      await db.seedBuiltInTemplates();
      await db.seedBuiltInTemplates();
      final after = await db.select(db.templatesTable).get();
      expect(after, hasLength(BuiltInTemplates.all.length));
      for (final row in after) {
        final old = before.firstWhere((r) => r.id == row.id);
        expect(row.createdAt, old.createdAt);
        expect(row.updatedAt, old.updatedAt, reason: 'unchanged => untouched');
      }
    });

    test('changed definitions are restored on the next seed', () async {
      await db.customStatement(
        "UPDATE templates SET name = 'Hacked', fields = '[]' WHERE id = 'login'",
      );
      await db.seedBuiltInTemplates();
      final login = await (db.select(
        db.templatesTable,
      )..where((t) => t.id.equals('login'))).getSingle();
      expect(login.name, BuiltInTemplates.login.name);
      expect(jsonDecode(login.fieldsJson), hasLength(4));
    });

    test('custom templates are left alone', () async {
      final now = DateTime.now().toUtc();
      await db
          .into(db.templatesTable)
          .insert(
            TemplatesTableCompanion.insert(
              id: 'custom-wifi',
              name: 'Wi-Fi',
              icon: 'wifi',
              fieldsJson: '[]',
              isBuiltIn: false,
              sortOrder: 99,
              createdAt: now,
              updatedAt: now,
            ),
          );
      await db.seedBuiltInTemplates();
      expect(
        await db.select(db.templatesTable).get(),
        hasLength(BuiltInTemplates.all.length + 1),
      );
    });
  });

  group('migrations', () {
    test('a schema-1 vault gains the attachments table, data intact', () async {
      final key = randomKeyHex();
      var db = open(key);
      await db.customStatement(
        'INSERT INTO items (id, template_id, payload, revision, created_at, '
        "updated_at) VALUES ('i1', 'login', x'01', 1, '2026-01-01', "
        "'2026-01-01')",
      );
      // Turn it back into a version-1 database.
      await db.customStatement('DROP TABLE item_history_attachments');
      await db.customStatement('DROP TABLE item_history');
      await db.customStatement('DROP TABLE attachments');
      await db.customStatement('PRAGMA user_version = 1');
      await db.close();

      db = open(key);
      expect(await db.select(db.attachmentsTable).get(), isEmpty);
      expect(await db.select(db.itemsTable).get(), hasLength(1));
      expect(await db.select(db.itemHistoryTable).get(), isEmpty);
      final version = await db.customSelect('PRAGMA user_version').getSingle();
      expect(version.data.values.single, 3);
      await db.close();
    });

    test('a schema-2 vault gains item history; items and files intact', () async {
      final key = randomKeyHex();
      var db = open(key);
      await db.customStatement(
        'INSERT INTO items (id, template_id, payload, revision, created_at, '
        "updated_at) VALUES ('i1', 'login', x'01', 1, '2026-01-01', "
        "'2026-01-01')",
      );
      await db.customStatement(
        'INSERT INTO attachments (id, item_id, wrapped_key, meta, created_at) '
        "VALUES ('a1', 'i1', x'02', x'03', '2026-01-01')",
      );
      // Turn it back into a version-2 database (no history, no is_current).
      await db.customStatement('DROP TABLE item_history_attachments');
      await db.customStatement('DROP TABLE item_history');
      await db.customStatement(
        'ALTER TABLE attachments DROP COLUMN is_current',
      );
      await db.customStatement('PRAGMA user_version = 2');
      await db.close();

      db = open(key);
      final version = await db.customSelect('PRAGMA user_version').getSingle();
      expect(version.data.values.single, 3);
      expect(await db.select(db.itemsTable).get(), hasLength(1));
      final attachment = await db.select(db.attachmentsTable).getSingle();
      expect(attachment.id, 'a1');
      expect(
        attachment.isCurrent,
        isTrue,
        reason: 'existing files stay current',
      );
      // The new tables work.
      await db
          .into(db.itemHistoryTable)
          .insert(
            ItemHistoryTableCompanion.insert(
              id: 'h1',
              itemId: 'i1',
              versionNumber: 1,
              payload: Uint8List.fromList([1]),
              changedFields: Uint8List.fromList([2]),
              createdAt: DateTime.utc(2026),
            ),
          );
      await db
          .into(db.historyAttachmentsTable)
          .insert(
            HistoryAttachmentsTableCompanion.insert(
              historyId: 'h1',
              attachmentId: 'a1',
            ),
          );
      expect(await db.select(db.itemHistoryTable).get(), hasLength(1));
      // Deleting the item cascades to its history (foreign keys are on).
      await db.customStatement("DELETE FROM attachments WHERE id = 'a1'");
      await db.customStatement("DELETE FROM items WHERE id = 'i1'");
      expect(await db.select(db.itemHistoryTable).get(), isEmpty);
      expect(await db.select(db.historyAttachmentsTable).get(), isEmpty);
      await db.close();
    });
  });
}
