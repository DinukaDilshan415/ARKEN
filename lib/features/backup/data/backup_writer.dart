import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:sodium/sodium.dart';

import 'package:arken/features/items/domain/attachment.dart';
import 'package:arken/features/items/domain/item_history.dart';
import 'package:arken/features/items/domain/item_template.dart';
import 'package:arken/features/items/domain/vault_item.dart';

import 'backup_codec.dart';
import 'backup_format.dart';

/// Everything that goes into a backup. Attachment bytes are loaded lazily,
/// one at a time, and wiped after writing.
class BackupContents {
  const BackupContents({
    required this.templates,
    required this.items,
    required this.attachments,
    required this.createdAt,
    required this.platform,
    this.history = const [],
  });

  final List<ItemTemplate> templates;

  /// Including trashed items.
  final List<VaultItem> items;

  /// Previous versions of the items (format 2).
  final List<ItemVersion> history;
  final List<(Attachment, Future<Uint8List> Function())> attachments;
  final DateTime createdAt;
  final String platform;
}

/// Streams a `.arken` file: plaintext header, then secretstream frames.
class BackupWriter {
  BackupWriter(this._sodium);

  final Sodium _sodium;

  /// Writes to `<file>.tmp`, then renames to [file]. Returns its size.
  /// [onProgress] receives 0–1 as records are written.
  Future<int> writeFile({
    required File file,
    required BackupHeader header,
    required SecureKey key,
    required BackupContents contents,
    void Function(double progress)? onProgress,
  }) async {
    final tmp = File('${file.path}.tmp');
    try {
      final sink = tmp.openWrite();
      var failed = false;
      try {
        final headerBytes = header.encode();
        sink.add(headerBytes);
        final messages = _sodium.crypto.secretStream.pushEx(
          messageStream: _records(
            contents,
            headerBytes,
            header.version,
            onProgress,
          ),
          key: key,
        );
        await for (final m in messages) {
          sink.add(encodeFrame(m.message));
        }
        await sink.flush();
      } catch (_) {
        failed = true;
        rethrow;
      } finally {
        try {
          await sink.close();
        } on FileSystemException {
          if (!failed) rethrow;
        }
      }
      if (file.existsSync()) await file.delete();
      await tmp.rename(file.path);
      return file.lengthSync();
    } catch (_) {
      if (tmp.existsSync()) await tmp.delete();
      rethrow;
    }
  }

  Stream<SecretStreamPlainMessage> _records(
    BackupContents c,
    Uint8List headerBytes,
    int version,
    void Function(double)? onProgress,
  ) async* {
    if (version < 2 && c.history.isNotEmpty) {
      throw ArgumentError('Format $version cannot hold item history');
    }
    final entries = <Map<String, Object?>>[];
    final live = c.items.where((i) => !i.isDeleted).length;
    final attachmentBytes = c.attachments.fold<int>(
      0,
      (sum, a) => sum + a.$1.size,
    );
    final totalUnits =
        c.templates.length +
        c.items.length +
        c.history.length +
        attachmentBytes;
    var doneUnits = 0;
    void progress(int units) {
      doneUnits += units;
      if (totalUnits > 0) onProgress?.call(doneUnits / totalUnits);
    }

    // info – bound to the plaintext header via associated data.
    yield SecretStreamPlainMessage(
      BackupRecord.json(RecordType.info, {
        'app': 'ARKEN',
        'formatVersion': version,
        'createdAt': c.createdAt.toUtc().toIso8601String(),
        'platform': c.platform,
        'items': live,
        'trashedItems': c.items.length - live,
        'attachments': c.attachments.length,
        'attachmentBytes': attachmentBytes,
        if (version >= 2) 'history': c.history.length,
      }).encode(),
      additionalData: headerBytes,
    );

    for (final t in c.templates) {
      final record = BackupRecord.json(
        RecordType.template,
        BackupCodec.template(t),
      );
      entries.add(_entry('template', t.id, record.payload));
      yield SecretStreamPlainMessage(record.encode());
      progress(1);
    }

    for (final i in c.items) {
      final record = BackupRecord.json(RecordType.item, BackupCodec.item(i));
      entries.add(_entry('item', i.id, record.payload));
      yield SecretStreamPlainMessage(record.encode());
      record.payload.fillRange(0, record.payload.length, 0);
      progress(1);
    }

    for (final v in c.history) {
      final record = BackupRecord.json(
        RecordType.history,
        BackupCodec.history(v),
      );
      entries.add(_entry('history', v.id, record.payload));
      yield SecretStreamPlainMessage(record.encode());
      record.payload.fillRange(0, record.payload.length, 0);
      progress(1);
    }

    for (final (attachment, load) in c.attachments) {
      yield SecretStreamPlainMessage(
        BackupRecord.json(
          RecordType.attachmentBegin,
          BackupCodec.attachment(attachment),
        ).encode(),
      );
      final bytes = await load();
      try {
        entries.add(_entry('attachment', attachment.id, bytes));
        for (var o = 0; o < bytes.length; o += BackupFormat.dataChunkBytes) {
          final end = (o + BackupFormat.dataChunkBytes).clamp(0, bytes.length);
          yield SecretStreamPlainMessage(
            BackupRecord(
              RecordType.attachmentData,
              Uint8List.sublistView(bytes, o, end),
            ).encode(),
          );
          progress(end - o);
        }
      } finally {
        bytes.fillRange(0, bytes.length, 0);
      }
      yield SecretStreamPlainMessage(
        BackupRecord(RecordType.attachmentEnd, Uint8List(0)).encode(),
      );
    }

    yield SecretStreamPlainMessage(
      BackupRecord.json(RecordType.manifest, {'entries': entries}).encode(),
      tag: SecretStreamMessageTag.finalPush,
    );
    onProgress?.call(1);
  }

  Map<String, Object?> _entry(String type, String id, Uint8List bytes) => {
    'type': type,
    'id': id,
    'size': bytes.length,
    'blake2b': _sodium.bin2hex(
      _sodium.crypto.genericHash(message: bytes, outLen: 32),
    ),
  };
}
