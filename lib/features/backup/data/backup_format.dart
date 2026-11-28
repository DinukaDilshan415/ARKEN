import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:meta/meta.dart';

import 'package:arken/core/crypto/crypto.dart';
import 'package:arken/features/backup/domain/backup_models.dart';

/// Constants and binary helpers for the `.arken` format. See
/// `docs/backup.md`.
abstract final class BackupFormat {
  static final magic = ascii.encode('ARKENBAK');
  static const version = 1;
  static const kdfArgon2id13 = 1;
  static const saltBytes = 16;
  static const headerLength = 36;

  /// Largest body frame accepted (well above the 64 KiB records written).
  static const maxFrameBytes = 1024 * 1024;

  /// Attachment bytes per `attachmentData` record.
  static const dataChunkBytes = 64 * 1024;

  static const fileExtension = 'arken';
}

/// Record types inside the encrypted stream.
abstract final class RecordType {
  static const info = 1;
  static const template = 2;
  static const item = 3;
  static const attachmentBegin = 4;
  static const attachmentData = 5;
  static const attachmentEnd = 6;
  static const manifest = 15;
}

/// The plaintext 36-byte header.
@immutable
class BackupHeader {
  const BackupHeader({
    required this.passwordKind,
    required this.kdfParams,
    required this.salt,
  });

  final BackupPasswordKind passwordKind;
  final KdfParams kdfParams;
  final Uint8List salt;

  Uint8List encode() {
    final out = Uint8List(BackupFormat.headerLength);
    final view = ByteData.sublistView(out);
    out.setRange(0, 8, BackupFormat.magic);
    out[8] = BackupFormat.version;
    out[9] = passwordKind.code;
    out[10] = BackupFormat.kdfArgon2id13;
    out[11] = 0;
    view.setUint32(12, kdfParams.opsLimit);
    view.setUint32(16, kdfParams.memLimit ~/ 1024);
    out.setRange(20, 36, salt);
    return out;
  }

  /// Throws [BackupFormatException] for anything that isn't a valid v1
  /// header, including KDF parameters weaker than the minimum.
  factory BackupHeader.decode(Uint8List bytes) {
    if (bytes.length < BackupFormat.headerLength) {
      throw const BackupFormatException('File is too short');
    }
    for (var i = 0; i < 8; i++) {
      if (bytes[i] != BackupFormat.magic[i]) {
        throw const BackupFormatException('Not an ARKEN backup');
      }
    }
    if (bytes[8] != BackupFormat.version) {
      throw const BackupFormatException(
        'This backup was made by a newer version of ARKEN',
      );
    }
    final kind = BackupPasswordKind.fromCode(bytes[9]);
    if (kind == null || bytes[10] != BackupFormat.kdfArgon2id13) {
      throw const BackupFormatException('Unsupported backup settings');
    }
    final view = ByteData.sublistView(bytes);
    final params = KdfParams(
      opsLimit: view.getUint32(12),
      memLimit: view.getUint32(16) * 1024,
    );
    try {
      params.validate();
    } on ArgumentError {
      throw const BackupFormatException('Backup key settings are too weak');
    }
    return BackupHeader(
      passwordKind: kind,
      kdfParams: params,
      salt: Uint8List.fromList(bytes.sublist(20, 36)),
    );
  }

  /// Reads just the header of [file].
  static Future<BackupHeader> read(File file) async {
    final raf = await file.open();
    try {
      return BackupHeader.decode(await raf.read(BackupFormat.headerLength));
    } finally {
      await raf.close();
    }
  }
}

/// `u32 big-endian length | bytes`.
Uint8List encodeFrame(List<int> payload) {
  final out = Uint8List(4 + payload.length);
  ByteData.sublistView(out).setUint32(0, payload.length);
  out.setRange(4, out.length, payload);
  return out;
}

/// Splits a byte stream (starting right after the header) into frames.
/// Errors with [BackupCorruptException] on an oversized or cut-off frame.
Stream<Uint8List> decodeFrames(Stream<List<int>> body) async* {
  final buffer = BytesBuilder(copy: false);
  var pending = Uint8List(0);

  await for (final chunk in body) {
    buffer
      ..add(pending)
      ..add(chunk);
    pending = buffer.takeBytes();
    var offset = 0;
    while (pending.length - offset >= 4) {
      final length = ByteData.sublistView(pending, offset).getUint32(0);
      if (length > BackupFormat.maxFrameBytes) {
        throw const BackupCorruptException('Frame too large');
      }
      if (pending.length - offset - 4 < length) break;
      yield Uint8List.sublistView(pending, offset + 4, offset + 4 + length);
      offset += 4 + length;
    }
    pending = Uint8List.sublistView(pending, offset);
  }
  if (pending.isNotEmpty) {
    throw const BackupCorruptException('File ends in the middle of a frame');
  }
}

/// A decrypted record.
@immutable
class BackupRecord {
  const BackupRecord(this.type, this.payload);

  final int type;
  final Uint8List payload;

  Map<String, Object?> get json =>
      (jsonDecode(utf8.decode(payload)) as Map).cast<String, Object?>();

  Uint8List encode() => Uint8List.fromList([type, ...payload]);

  factory BackupRecord.decode(Uint8List bytes) {
    if (bytes.isEmpty) throw const BackupCorruptException('Empty record');
    return BackupRecord(bytes[0], Uint8List.sublistView(bytes, 1));
  }

  factory BackupRecord.json(int type, Map<String, Object?> value) =>
      BackupRecord(type, Uint8List.fromList(utf8.encode(jsonEncode(value))));
}
