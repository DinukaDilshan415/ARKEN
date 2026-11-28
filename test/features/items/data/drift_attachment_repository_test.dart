import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:sodium/sodium_sumo.dart';

import 'package:arken/core/crypto/crypto.dart';
import 'package:arken/core/database/sqlcipher_executor.dart';
import 'package:arken/core/database/vault_database.dart';
import 'package:arken/features/items/data/drift_attachment_repository.dart';
import 'package:arken/features/items/data/drift_item_repository.dart';
import 'package:arken/features/items/data/drift_template_repository.dart';
import 'package:arken/features/items/domain/attachment_repository.dart';
import 'package:arken/features/items/domain/item_repository.dart';
import 'package:arken/features/items/domain/vault_item.dart';

void main() {
  late SodiumSumo sodium;
  late VaultDatabase db;
  late Directory dir;
  late SecureKey vaultKey;
  late DriftItemRepository items;
  late String itemId;
  var nextId = 0;

  setUpAll(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    sodium = await SodiumSumoInit.init();
  });

  DriftAttachmentRepository repo({SecureKey? key, int? maxBytes}) =>
      DriftAttachmentRepository(
        db: db,
        cipher: AttachmentCipher(sodium),
        metaCipher: ItemCipher(
          sodium,
          context: ItemCipher.attachmentMetaContext,
        ),
        vaultKey: (key ?? vaultKey).copy(),
        directory: dir,
        newId: () => 'att${nextId++}',
        maxBytes: maxBytes ?? 50 * 1024 * 1024,
      );

  setUp(() async {
    db = VaultDatabase(
      sqlCipherMemoryExecutor(sodium.bin2hex(sodium.randombytes.buf(32))),
    );
    dir = Directory.systemTemp.createTempSync('arken_att_');
    vaultKey = sodium.secureRandom(32);
    items = DriftItemRepository(
      db: db,
      cipher: ItemCipher(sodium),
      vaultKey: vaultKey.copy(),
      templates: DriftTemplateRepository(db),
      newId: () => 'item${nextId++}',
      beforePurge: (id) => repo().deleteAllForItem(id),
    );
    itemId = (await items.create(
      templateId: 'identity',
      content: const ItemContent(
        title: 'Passport',
        fields: {'documentNumber': 'N1234567'},
      ),
    )).id;
  });

  tearDown(() async {
    await db.close();
    try {
      dir.deleteSync(recursive: true);
    } on FileSystemException {
      // ignore
    }
  });

  final pdf = Uint8List.fromList(
    utf8.encode('%PDF-1.7\nPassport N1234567 scan\n' * 5000),
  );

  Future<String> add(
    DriftAttachmentRepository r, {
    String name = 'passport_scan.pdf',
    Uint8List? bytes,
  }) async => (await r.add(
    itemId: itemId,
    name: name,
    source: Stream.value(bytes ?? pdf),
  )).id;

  List<String> filesOnDisk() =>
      dir.listSync().map((f) => f.uri.pathSegments.last).toList()..sort();

  test('add stores ciphertext on disk and encrypted metadata', () async {
    final r = repo();
    final a = await r.add(
      itemId: itemId,
      name: 'passport_scan.pdf',
      source: Stream.value(pdf),
    );
    expect(a.name, 'passport_scan.pdf');
    expect(a.mimeType, 'application/pdf');
    expect(a.size, pdf.length);
    expect(a.isPdf, isTrue);

    expect(filesOnDisk(), ['${a.id}.bin']);
    final onDisk = latin1.decode(
      File('${dir.path}/${a.id}.bin').readAsBytesSync(),
    );
    expect(onDisk, isNot(contains('%PDF')));
    expect(onDisk, isNot(contains('N1234567')));

    final row = await db.select(db.attachmentsTable).getSingle();
    expect(latin1.decode(row.meta), isNot(contains('passport_scan')));
    expect(latin1.decode(row.meta), isNot(contains('application/pdf')));
  });

  test('open decrypts to the original bytes', () async {
    final r = repo();
    final id = await add(r);
    expect(await repo().open(id), pdf);
  });

  test('listForItem returns decrypted metadata, oldest first', () async {
    final r = repo();
    await add(r, name: 'front.jpg', bytes: Uint8List.fromList([1, 2, 3]));
    await add(r, name: 'back.png', bytes: Uint8List.fromList([4, 5]));
    final list = await repo().listForItem(itemId);
    expect(list.map((a) => a.name), ['front.jpg', 'back.png']);
    expect(list.map((a) => a.mimeType), ['image/jpeg', 'image/png']);
    expect(list.map((a) => a.size), [3, 2]);
    expect(await repo().listForItem('other'), isEmpty);
  });

  test('each attachment has its own file key', () async {
    final r = repo();
    final a = await add(r);
    final b = await add(r);
    final rows = await db.select(db.attachmentsTable).get();
    final keys = [
      for (final id in [a, b])
        AttachmentCipher(sodium)
            .unwrapFileKey(
              wrapped: WrappedKey.fromBytes(
                rows.firstWhere((x) => x.id == id).wrappedKey,
              ),
              vaultKey: vaultKey,
              attachmentId: id,
            )
            .extractBytes(),
    ];
    expect(keys[0], isNot(keys[1]));
  });

  test('another vault key can neither list nor open', () async {
    final id = await add(repo());
    final other = repo(key: sodium.secureRandom(32));
    expect(await other.listForItem(itemId), isEmpty);
    await expectLater(
      other.open(id),
      throwsA(isA<DecryptionFailedException>()),
    );
  });

  test('tampered file fails to open', () async {
    final id = await add(repo());
    final file = File('${dir.path}/$id.bin');
    final bytes = file.readAsBytesSync()..[1000] ^= 1;
    file.writeAsBytesSync(bytes);
    await expectLater(
      repo().open(id),
      throwsA(isA<DecryptionFailedException>()),
    );
  });

  test('files swapped between attachments fail to open', () async {
    final r = repo();
    final a = await add(r, bytes: Uint8List.fromList([1, 2, 3]));
    final b = await add(r, bytes: Uint8List.fromList([4, 5, 6]));
    final fa = File('${dir.path}/$a.bin');
    final fb = File('${dir.path}/$b.bin');
    final tmp = fa.readAsBytesSync();
    fa.writeAsBytesSync(fb.readAsBytesSync());
    fb.writeAsBytesSync(tmp);
    await expectLater(r.open(a), throwsA(isA<DecryptionFailedException>()));
  });

  test('missing file is reported', () async {
    final id = await add(repo());
    File('${dir.path}/$id.bin').deleteSync();
    await expectLater(
      repo().open(id),
      throwsA(isA<AttachmentMissingException>()),
    );
  });

  test('too large: rejected, nothing left behind', () async {
    final r = repo(maxBytes: 1000);
    await expectLater(
      add(r, bytes: Uint8List(1001)),
      throwsA(isA<AttachmentTooLargeException>()),
    );
    expect(filesOnDisk(), isEmpty);
    expect(await db.select(db.attachmentsTable).get(), isEmpty);
  });

  test('failing source stream: nothing left behind', () async {
    final r = repo();
    await expectLater(
      r.add(
        itemId: itemId,
        name: 'x.pdf',
        source: Stream<List<int>>.error(const FileSystemException('boom')),
      ),
      throwsA(isA<FileSystemException>()),
    );
    expect(filesOnDisk(), isEmpty);
  });

  test('unknown item is rejected and its file removed', () async {
    await expectLater(
      repo().add(itemId: 'nope', name: 'x.pdf', source: Stream.value([1])),
      throwsA(anything),
    );
    expect(filesOnDisk(), isEmpty);
  });

  test('delete removes row and file', () async {
    final r = repo();
    final id = await add(r);
    await r.delete(id);
    expect(filesOnDisk(), isEmpty);
    expect(await r.listForItem(itemId), isEmpty);
  });

  test('purging the item deletes its attachments', () async {
    final r = repo();
    await add(r);
    await add(r);
    await items.purge(itemId);
    expect(filesOnDisk(), isEmpty);
    expect(await db.select(db.attachmentsTable).get(), isEmpty);
  });

  test('trashing the item keeps its attachments', () async {
    final r = repo();
    await add(r);
    await items.delete(itemId);
    expect(await r.listForItem(itemId), hasLength(1));
  });

  test('dispose (lock) blocks every operation', () async {
    final r = repo();
    final id = await add(r);
    r.dispose();
    final locked = throwsA(isA<VaultLockedException>());
    await expectLater(r.listForItem(itemId), locked);
    await expectLater(r.open(id), locked);
    await expectLater(add(r), locked);
    await expectLater(r.delete(id), locked);
  });

  test('lock during encryption aborts and cleans up', () async {
    final r = repo();
    final source = Stream<List<int>>.fromFuture(
      Future.delayed(const Duration(milliseconds: 50), () => pdf),
    );
    final pending = r.add(itemId: itemId, name: 'x.pdf', source: source);
    r.dispose();
    await expectLater(pending, throwsA(isA<VaultLockedException>()));
    expect(filesOnDisk(), isEmpty);
  });
}
