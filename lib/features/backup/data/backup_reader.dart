import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:sodium/sodium.dart';

import 'package:arken/features/backup/domain/backup_models.dart';

import 'backup_format.dart';

/// A record handed to the consumer of [BackupReader.read]. Attachment data
/// arrives as `attachmentData` records between begin and end.
typedef RecordHandler = Future<void> Function(BackupRecord record);

/// What the reader learned from the `info` record.
class BackupInfo {
  const BackupInfo({
    required this.createdAt,
    required this.platform,
    required this.items,
    required this.trashedItems,
    required this.attachments,
    required this.attachmentBytes,
  });

  final DateTime createdAt;
  final String platform;
  final int items;
  final int trashedItems;
  final int attachments;
  final int attachmentBytes;
}

/// Decrypts and validates a `.arken` file (see `docs/backup.md`):
/// record order, attachment sizes, and every entry against the manifest.
class BackupReader {
  BackupReader(this._sodium);

  final Sodium _sodium;

  /// Reads the whole file. [onRecord] sees every record except `info` and
  /// `manifest`, in order. Completes only once the manifest has been
  /// verified; until then callers must treat what they received as
  /// provisional.
  ///
  /// Throws [BackupWrongPasswordException] if [key] can't decrypt the first
  /// record, [BackupCorruptException] for anything wrong later.
  Future<BackupInfo> read(
    File file,
    SecureKey key, {
    RecordHandler? onRecord,
  }) async {
    final header = await file.open().then((raf) async {
      try {
        return await raf.read(BackupFormat.headerLength);
      } finally {
        await raf.close();
      }
    });
    BackupHeader.decode(header); // format check

    var frameIndex = 0;
    final cipher = decodeFrames(file.openRead(BackupFormat.headerLength)).map(
      (frame) => SecretStreamCipherMessage(
        frame,
        // Frame 0 is the secretstream header; frame 1 (info) is bound to
        // the plaintext header.
        additionalData: frameIndex++ == 1 ? header : null,
      ),
    );

    final state = _ReadState(_sodium);
    var decrypted = 0;
    try {
      await for (final plain in _sodium.crypto.secretStream.pullEx(
        cipherStream: cipher,
        key: key,
      )) {
        final record = BackupRecord.decode(plain.message);
        decrypted++;
        final isFinal = plain.tag == SecretStreamMessageTag.finalPush;
        await state.accept(record, isFinal: isFinal, onRecord: onRecord);
      }
    } on BackupCorruptException {
      rethrow;
    } on _HandlerFailure catch (f) {
      // The consumer (e.g. the restorer) failed: report its error as-is.
      Error.throwWithStackTrace(f.error, f.stackTrace);
    } on StreamClosedEarlyException {
      throw const BackupCorruptException('The backup is incomplete');
    } on Exception {
      // SodiumException (bad MAC), StreamClosedEarlyException (truncated),
      // InvalidHeaderException, StateError after FINAL (trailing data).
      if (decrypted == 0) throw const BackupWrongPasswordException();
      throw const BackupCorruptException('The backup is damaged or incomplete');
    } on StateError {
      throw const BackupCorruptException('Unexpected data after the end');
    }
    return state.finish();
  }
}

/// Wraps an error thrown by the [RecordHandler] so it isn't mistaken for a
/// decryption failure.
class _HandlerFailure implements Exception {
  const _HandlerFailure(this.error, this.stackTrace);
  final Object error;
  final StackTrace stackTrace;
}

Future<void> _deliver(RecordHandler? handler, BackupRecord r) async {
  if (handler == null) return;
  try {
    await handler(r);
  } catch (e, st) {
    throw _HandlerFailure(e, st);
  }
}

class _ReadState {
  _ReadState(this._sodium);

  final Sodium _sodium;
  BackupInfo? _info;
  var _formatVersion = 0;
  var _done = false;
  final _seen = <String, ({int size, String hash})>{};

  // Current attachment, if inside begin/end.
  String? _attachmentId;
  int _attachmentSize = 0;
  int _attachmentRead = 0;
  GenericHashConsumer? _attachmentHash;

  Future<void> accept(
    BackupRecord r, {
    required bool isFinal,
    RecordHandler? onRecord,
  }) async {
    if (_done) throw const BackupCorruptException('Data after the manifest');
    if (_info == null && r.type != RecordType.info) {
      throw const BackupCorruptException('Missing info record');
    }
    if (_attachmentId != null &&
        r.type != RecordType.attachmentData &&
        r.type != RecordType.attachmentEnd) {
      throw const BackupCorruptException('Unterminated attachment');
    }
    if (isFinal != (r.type == RecordType.manifest)) {
      throw const BackupCorruptException('Manifest must be the final record');
    }

    switch (r.type) {
      case RecordType.info:
        if (_info != null) throw const BackupCorruptException('Duplicate info');
        _info = _parseInfo(r);
      case RecordType.template:
        _record('template', r);
        await _deliver(onRecord, r);
      case RecordType.item:
        _record('item', r);
        await _deliver(onRecord, r);
      case RecordType.history:
        if (_formatVersion < 2) {
          throw const BackupCorruptException('History in a version 1 backup');
        }
        _record('history', r);
        await _deliver(onRecord, r);
      case RecordType.attachmentBegin:
        final j = _json(r);
        final id = j['id'];
        final size = j['size'];
        if (id is! String || size is! int || size < 0) {
          throw const BackupCorruptException('Malformed attachment');
        }
        _attachmentId = id;
        _attachmentSize = size;
        _attachmentRead = 0;
        _attachmentHash = _sodium.crypto.genericHash.createConsumer(outLen: 32);
        await _deliver(onRecord, r);
      case RecordType.attachmentData:
        if (_attachmentId == null) {
          throw const BackupCorruptException('Attachment data out of place');
        }
        _attachmentRead += r.payload.length;
        if (_attachmentRead > _attachmentSize) {
          throw const BackupCorruptException('Attachment larger than declared');
        }
        _attachmentHash!.add(Uint8List.fromList(r.payload));
        await _deliver(onRecord, r);
      case RecordType.attachmentEnd:
        final id = _attachmentId;
        if (id == null || _attachmentRead != _attachmentSize) {
          throw const BackupCorruptException('Attachment size mismatch');
        }
        final hash = await _attachmentHash!.close();
        _add('attachment', id, _attachmentSize, _sodium.bin2hex(hash));
        _attachmentId = null;
        _attachmentHash = null;
        await _deliver(onRecord, r);
      case RecordType.manifest:
        _verifyManifest(_json(r));
        _done = true;
      default:
        throw BackupCorruptException('Unknown record type ${r.type}');
    }
  }

  BackupInfo finish() {
    if (!_done) throw const BackupCorruptException('Missing manifest');
    return _info!;
  }

  void _record(String type, BackupRecord r) {
    final id = _json(r)['id'];
    if (id is! String) throw const BackupCorruptException('Record without id');
    _add(
      type,
      id,
      r.payload.length,
      _sodium.bin2hex(
        _sodium.crypto.genericHash(message: r.payload, outLen: 32),
      ),
    );
  }

  void _add(String type, String id, int size, String hash) {
    final key = '$type:$id';
    if (_seen.containsKey(key)) {
      throw BackupCorruptException('Duplicate $type $id');
    }
    _seen[key] = (size: size, hash: hash);
  }

  void _verifyManifest(Map<String, Object?> manifest) {
    final entries = manifest['entries'];
    if (entries is! List) throw const BackupCorruptException('Bad manifest');
    if (entries.length != _seen.length) {
      throw const BackupCorruptException('Manifest count mismatch');
    }
    for (final e in entries) {
      if (e is! Map) throw const BackupCorruptException('Bad manifest entry');
      final seen = _seen['${e['type']}:${e['id']}'];
      if (seen == null || seen.size != e['size'] || seen.hash != e['blake2b']) {
        throw BackupCorruptException('Checksum mismatch for ${e['id']}');
      }
    }
  }

  BackupInfo _parseInfo(BackupRecord r) {
    final j = _json(r);
    try {
      final version = j['formatVersion'];
      if (j['app'] != 'ARKEN' ||
          version is! int ||
          version < BackupFormat.minVersion ||
          version > BackupFormat.version) {
        throw const BackupCorruptException('Unsupported backup contents');
      }
      _formatVersion = version;
      return BackupInfo(
        createdAt: DateTime.parse(j['createdAt']! as String),
        platform: j['platform']! as String,
        items: j['items']! as int,
        trashedItems: j['trashedItems']! as int,
        attachments: j['attachments']! as int,
        attachmentBytes: j['attachmentBytes']! as int,
      );
    } on TypeError {
      throw const BackupCorruptException('Malformed info');
    } on FormatException {
      throw const BackupCorruptException('Malformed info');
    }
  }

  static Map<String, Object?> _json(BackupRecord r) {
    try {
      return r.json;
    } on FormatException {
      throw const BackupCorruptException('Malformed record');
    } on TypeError {
      throw const BackupCorruptException('Malformed record');
    }
  }
}
