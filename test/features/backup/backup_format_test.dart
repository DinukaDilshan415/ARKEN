import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:sodium/sodium_sumo.dart';

import 'package:arken/core/crypto/crypto.dart';
import 'package:arken/features/backup/data/backup_codec.dart';
import 'package:arken/features/backup/data/backup_format.dart';
import 'package:arken/features/backup/data/backup_reader.dart';
import 'package:arken/features/backup/data/backup_writer.dart';
import 'package:arken/features/backup/domain/backup_models.dart';
import 'package:arken/features/items/data/built_in_templates.dart';
import 'package:arken/features/items/domain/attachment.dart';
import 'package:arken/features/items/domain/vault_item.dart';

void main() {
  late SodiumSumo sodium;
  late Directory dir;
  late SecureKey key;
  late Uint8List photo;

  setUpAll(() async {
    sodium = await SodiumSumoInit.init();
    photo = sodium.randombytes.buf(1000);
  });
  setUp(() {
    dir = Directory.systemTemp.createTempSync('arken_bak_');
    key = sodium.secureRandom(32);
  });
  tearDown(() => dir.deleteSync(recursive: true));

  final created = DateTime.utc(2026, 11, 16, 21, 42);
  VaultItem item(String id, String title, {bool deleted = false}) => VaultItem(
    id: id,
    templateId: 'login',
    content: ItemContent(
      title: title,
      fields: {'username': 'kasun', 'password': 'S3cret-$id'},
    ),
    revision: 2,
    createdAt: created,
    updatedAt: created.add(const Duration(days: 1)),
    deletedAt: deleted ? created : null,
  );

  // A 200 KB "PDF" so it spans several data records.
  final pdf = Uint8List.fromList(utf8.encode('%PDF passport N1234567 ' * 9000));

  BackupHeader header() => BackupHeader(
    passwordKind: BackupPasswordKind.separate,
    kdfParams: KdfParams.interactive,
    salt: sodium.randombytes.buf(16),
  );

  BackupContents contents() => BackupContents(
    templates: BuiltInTemplates.all,
    items: [item('a', 'Gmail'), item('b', 'Old', deleted: true)],
    attachments: [
      (
        Attachment(
          id: 'x1',
          itemId: 'a',
          name: 'scan.pdf',
          mimeType: 'application/pdf',
          size: pdf.length,
          createdAt: created,
        ),
        () async => Uint8List.fromList(pdf),
      ),
      (
        Attachment(
          id: 'x2',
          itemId: 'a',
          name: 'photo.png',
          mimeType: 'image/png',
          size: photo.length,
          createdAt: created,
        ),
        () async => Uint8List.fromList(photo),
      ),
    ],
    createdAt: created,
    platform: 'android',
  );

  Future<File> writeBackup({BackupContents? c}) async {
    final file = File('${dir.path}/test.arken');
    await BackupWriter(sodium).writeFile(
      file: file,
      header: header(),
      key: key,
      contents: c ?? contents(),
    );
    return file;
  }

  Future<List<BackupRecord>> readAll(File file, {SecureKey? with_}) async {
    final records = <BackupRecord>[];
    await BackupReader(sodium).read(
      file,
      with_ ?? key,
      onRecord: (r) async =>
          records.add(BackupRecord(r.type, Uint8List.fromList(r.payload))),
    );
    return records;
  }

  group('round-trip', () {
    test('everything written is read back, in order', () async {
      final file = await writeBackup();
      final info = await BackupReader(sodium).read(file, key);
      expect(info.items, 1);
      expect(info.trashedItems, 1);
      expect(info.attachments, 2);
      expect(info.attachmentBytes, pdf.length + photo.length);
      expect(info.platform, 'android');
      expect(info.createdAt, created);

      final records = await readAll(file);
      final templates = records
          .where((r) => r.type == RecordType.template)
          .map((r) => BackupCodec.templateFrom(r.json))
          .toList();
      expect(templates.map((t) => t.id), BuiltInTemplates.all.map((t) => t.id));

      final items = records
          .where((r) => r.type == RecordType.item)
          .map((r) => BackupCodec.itemFrom(r.json))
          .toList();
      expect(items.map((i) => i.id), ['a', 'b']);
      expect(items.first.content.fields['password'], 'S3cret-a');
      expect(items.first.revision, 2);
      expect(items.last.deletedAt, created);

      // Reassemble attachments.
      final files = <String, BytesBuilder>{};
      String? current;
      for (final r in records) {
        if (r.type == RecordType.attachmentBegin) {
          current = BackupCodec.attachmentFrom(r.json).id;
          files[current] = BytesBuilder();
        } else if (r.type == RecordType.attachmentData) {
          files[current]!.add(r.payload);
        }
      }
      expect(files['x1']!.takeBytes(), pdf);
      expect(files['x2']!.takeBytes(), photo);
    });

    test('an empty vault round-trips', () async {
      final file = await writeBackup(
        c: BackupContents(
          templates: const [],
          items: const [],
          attachments: const [],
          createdAt: created,
          platform: 'windows',
        ),
      );
      final info = await BackupReader(sodium).read(file, key);
      expect(info.items, 0);
    });

    test('file starts with the header and contains no plaintext', () async {
      final file = await writeBackup();
      final bytes = file.readAsBytesSync();
      expect(ascii.decode(bytes.sublist(0, 8)), 'ARKENBAK');
      final h = BackupHeader.decode(bytes);
      expect(h.passwordKind, BackupPasswordKind.separate);
      expect(h.kdfParams, KdfParams.interactive);
      final text = latin1.decode(bytes);
      for (final secret in ['Gmail', 'S3cret', 'N1234567', 'scan.pdf']) {
        expect(text, isNot(contains(secret)), reason: secret);
      }
    });

    test('written via .tmp; no .tmp left behind', () async {
      await writeBackup();
      expect(dir.listSync().map((f) => f.uri.pathSegments.last), [
        'test.arken',
      ]);
    });

    test('a failing attachment load leaves no files', () async {
      final c = contents();
      final broken = BackupContents(
        templates: c.templates,
        items: c.items,
        attachments: [
          (
            c.attachments.first.$1,
            () async => throw const FileSystemException('x'),
          ),
        ],
        createdAt: created,
        platform: 'android',
      );
      await expectLater(
        writeBackup(c: broken),
        throwsA(isA<FileSystemException>()),
      );
      expect(dir.listSync(), isEmpty);
    });
  });

  group('wrong password', () {
    test('another key is reported as a wrong password', () async {
      final file = await writeBackup();
      await expectLater(
        BackupReader(sodium).read(file, sodium.secureRandom(32)),
        throwsA(isA<BackupWrongPasswordException>()),
      );
    });

    test('nothing is handed to the consumer', () async {
      final file = await writeBackup();
      var calls = 0;
      await expectLater(
        BackupReader(
          sodium,
        ).read(file, sodium.secureRandom(32), onRecord: (_) async => calls++),
        throwsA(isA<BackupWrongPasswordException>()),
      );
      expect(calls, 0);
    });
  });

  group('truncated file', () {
    test('every cut point is rejected', () async {
      final file = await writeBackup();
      final bytes = file.readAsBytesSync();
      final cuts = [
        bytes.length - 1,
        bytes.length - 20, // inside the final frame
        bytes.length ~/ 2,
        BackupFormat.headerLength + 4 + 24 + 10, // inside the info frame
        BackupFormat.headerLength + 4 + 24, // right after the stream header
      ];
      for (final cut in cuts) {
        final t = File('${dir.path}/cut.arken')
          ..writeAsBytesSync(bytes.sublist(0, cut));
        await expectLater(
          BackupReader(sodium).read(t, key),
          throwsA(isA<BackupCorruptException>()),
          reason: 'cut at $cut',
        );
      }
    });

    test('dropping whole final frame is rejected', () async {
      final file = await writeBackup();
      final bytes = file.readAsBytesSync();
      // Walk frames to find where the last one starts.
      var offset = BackupFormat.headerLength;
      var lastStart = offset;
      while (offset < bytes.length) {
        lastStart = offset;
        offset += 4 + ByteData.sublistView(bytes, offset).getUint32(0);
      }
      final t = File('${dir.path}/cut.arken')
        ..writeAsBytesSync(bytes.sublist(0, lastStart));
      await expectLater(
        BackupReader(sodium).read(t, key),
        throwsA(isA<BackupCorruptException>()),
      );
    });

    test('header only', () async {
      final file = await writeBackup();
      final t = File('${dir.path}/h.arken')
        ..writeAsBytesSync(
          file.readAsBytesSync().sublist(0, BackupFormat.headerLength),
        );
      await expectLater(
        BackupReader(sodium).read(t, key),
        throwsA(isA<BackupCorruptException>()),
      );
    });
  });

  group('tampering', () {
    test('a flipped bit anywhere in the body is rejected', () async {
      final file = await writeBackup();
      final bytes = file.readAsBytesSync();
      for (final pos in [
        BackupFormat.headerLength + 10, // stream header
        BackupFormat.headerLength + 40, // info
        bytes.length ~/ 2,
        bytes.length - 2,
      ]) {
        final t = File('${dir.path}/t.arken')
          ..writeAsBytesSync(Uint8List.fromList(bytes)..[pos] ^= 1);
        await expectLater(
          BackupReader(sodium).read(t, key),
          throwsA(
            anyOf(
              isA<BackupCorruptException>(),
              isA<BackupWrongPasswordException>(),
            ),
          ),
          reason: '$pos',
        );
      }
    });

    test('editing the header (password kind) breaks decryption', () async {
      final file = await writeBackup();
      final bytes = file.readAsBytesSync()
        ..[9] = BackupPasswordKind.master.code;
      final t = File('${dir.path}/t.arken')..writeAsBytesSync(bytes);
      await expectLater(
        BackupReader(sodium).read(t, key),
        throwsA(isA<BackupWrongPasswordException>()),
      );
    });

    test('trailing data after the final record is rejected', () async {
      final file = await writeBackup();
      final bytes = file.readAsBytesSync();
      final t = File('${dir.path}/t.arken')
        ..writeAsBytesSync([
          ...bytes,
          ...encodeFrame([1, 2, 3]),
        ]);
      await expectLater(
        BackupReader(sodium).read(t, key),
        throwsA(isA<BackupCorruptException>()),
      );
    });

    test(
      'authentic stream with a wrong manifest checksum is rejected',
      () async {
        final h = header();
        final hb = h.encode();
        final itemRecord = BackupRecord.json(
          RecordType.item,
          BackupCodec.item(item('a', 'Gmail')),
        );
        final messages = sodium.crypto.secretStream.pushEx(
          messageStream: Stream.fromIterable([
            SecretStreamPlainMessage(
              BackupRecord.json(RecordType.info, {
                'app': 'ARKEN',
                'formatVersion': 1,
                'createdAt': created.toIso8601String(),
                'platform': 'x',
                'items': 1,
                'trashedItems': 0,
                'attachments': 0,
                'attachmentBytes': 0,
              }).encode(),
              additionalData: hb,
            ),
            SecretStreamPlainMessage(itemRecord.encode()),
            SecretStreamPlainMessage(
              BackupRecord.json(RecordType.manifest, {
                'entries': [
                  {
                    'type': 'item',
                    'id': 'a',
                    'size': itemRecord.payload.length,
                    'blake2b': '00' * 32,
                  },
                ],
              }).encode(),
              tag: SecretStreamMessageTag.finalPush,
            ),
          ]),
          key: key,
        );
        final out = BytesBuilder()..add(hb);
        await for (final m in messages) {
          out.add(encodeFrame(m.message));
        }
        final t = File('${dir.path}/m.arken')
          ..writeAsBytesSync(out.takeBytes());
        await expectLater(
          BackupReader(sodium).read(t, key),
          throwsA(
            isA<BackupCorruptException>().having(
              (e) => e.message,
              'message',
              contains('Checksum'),
            ),
          ),
        );
      },
    );
  });

  group('header', () {
    test('round-trip', () {
      final h = header();
      final back = BackupHeader.decode(h.encode());
      expect(back.passwordKind, h.passwordKind);
      expect(back.kdfParams, h.kdfParams);
      expect(back.salt, h.salt);
    });

    test('rejects other files, newer versions and weak KDF settings', () {
      final good = header().encode();
      Matcher format() => throwsA(isA<BackupFormatException>());
      expect(
        () => BackupHeader.decode(Uint8List.fromList(utf8.encode('%PDF-1.7'))),
        format(),
      );
      expect(
        () => BackupHeader.decode(Uint8List.fromList(good)..[0] = 0),
        format(),
      );
      expect(
        () => BackupHeader.decode(
          Uint8List.fromList(good)..[8] = BackupFormat.version + 1,
        ),
        format(),
      );
      expect(
        () => BackupHeader.decode(Uint8List.fromList(good)..[8] = 0),
        format(),
      );
      // Older supported versions still decode.
      expect(BackupHeader.decode(Uint8List.fromList(good)..[8] = 1).version, 1);
      expect(
        () => BackupHeader.decode(Uint8List.fromList(good)..[9] = 7),
        format(),
      );
      expect(
        () => BackupHeader.decode(Uint8List.fromList(good)..[10] = 2),
        format(),
      );
      final weak = Uint8List.fromList(good);
      ByteData.sublistView(weak).setUint32(16, 8); // 8 KiB
      expect(() => BackupHeader.decode(weak), format());
    });

    test('oversized frames are rejected before allocation', () async {
      final h = header().encode();
      final t = File('${dir.path}/big.arken')
        ..writeAsBytesSync([...h, 0x7F, 0xFF, 0xFF, 0xFF]);
      await expectLater(
        BackupReader(sodium).read(t, key),
        throwsA(isA<BackupCorruptException>()),
      );
    });
  });
}
