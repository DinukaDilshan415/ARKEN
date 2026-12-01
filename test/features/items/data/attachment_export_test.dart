import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:arken/core/crypto/attachment_cipher.dart';
import 'package:arken/features/items/data/attachment_exporter.dart';
import 'package:arken/features/items/data/attachment_picker.dart';
import 'package:arken/features/items/domain/attachment.dart';

void main() {
  group('PickedAttachment.readAll', () {
    test('returns a copy: wiping it never touches the source', () async {
      final source = [1, 2, 3, 4];
      final file = PickedAttachment(
        name: 'scan.png',
        size: 4,
        openRead: () => Stream.fromIterable([source.sublist(0, 2), source]),
      );
      final bytes = await file.readAll();
      expect(bytes, [1, 2, 1, 2, 3, 4]);
      bytes.fillRange(0, bytes.length, 0);
      expect(source, [1, 2, 3, 4]);
      expect(file.mimeType, 'image/png');
    });

    test('stops at the size limit', () async {
      final file = PickedAttachment(
        name: 'huge.pdf',
        size: 0,
        openRead: () => Stream.fromIterable([
          List.filled(maxAttachmentBytes, 0),
          [1],
        ]),
      );
      await expectLater(
        file.readAll(),
        throwsA(isA<AttachmentTooLargeException>()),
      );
    });
  });

  group('share copies', () {
    late Directory root;
    late PlatformAttachmentExporter exporter;

    setUp(() async {
      root = await Directory.systemTemp.createTemp('arken_share_test');
      exporter = PlatformAttachmentExporter(shareRoot: () async => root);
    });
    tearDown(() async {
      if (root.existsSync()) await root.delete(recursive: true);
    });

    Directory copy(String name, Duration age) {
      final dir = Directory('${root.path}/$name')..createSync();
      File('${dir.path}/scan.pdf')
        ..writeAsStringSync('%PDF')
        ..setLastModifiedSync(DateTime.now().subtract(age));
      return dir;
    }

    test('sweep removes copies older than the lifetime only', () async {
      final old = copy('old', const Duration(minutes: 5));
      final fresh = copy('fresh', Duration.zero);
      await exporter.sweep(olderThan: shareCopyLifetime);
      expect(old.existsSync(), isFalse);
      expect(fresh.existsSync(), isTrue);

      // Start-up sweep: everything.
      await exporter.sweep();
      expect(root.listSync(), isEmpty);
    });

    test('sweep without a share folder is a no-op', () async {
      await root.delete(recursive: true);
      await exporter.sweep();
      expect(root.existsSync(), isFalse);
    });
  });
}
