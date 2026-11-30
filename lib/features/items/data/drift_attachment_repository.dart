import 'dart:io';

import 'package:drift/drift.dart';
import 'package:path/path.dart' as p;
import 'package:sodium/sodium.dart';

import 'package:arken/core/crypto/crypto.dart';
import 'package:arken/core/database/vault_database.dart';
import 'package:arken/features/items/domain/attachment.dart';
import 'package:arken/features/items/domain/attachment_repository.dart';
import 'package:arken/features/items/domain/item_repository.dart';

/// Stores each attachment as `<directory>/<id>.bin`, encrypted under its own
/// key (see [AttachmentCipher]), with the wrapped key and encrypted metadata
/// in the vault database. Plaintext only ever exists in memory.
class DriftAttachmentRepository implements AttachmentRepository {
  /// Takes ownership of [vaultKey] (pass a copy).
  DriftAttachmentRepository({
    required this._db,
    required this._cipher,
    required this._metaCipher,
    required SecureKey vaultKey,
    required this._directory,
    required this._newId,
    DateTime Function()? clock,
    this.maxBytes = maxAttachmentBytes,
  }) : _key = vaultKey,
       _clock = clock ?? DateTime.now;

  final VaultDatabase _db;
  final AttachmentCipher _cipher;
  final ItemCipher _metaCipher;
  final Directory _directory;
  final String Function() _newId;
  final DateTime Function() _clock;
  final int maxBytes;
  SecureKey? _key;

  static const _metaVersion = 1;

  /// Wipes the vault key copy. Later calls throw [VaultLockedException].
  void dispose() {
    _key?.dispose();
    _key = null;
  }

  SecureKey get _vaultKey => _key ?? (throw const VaultLockedException());

  void _ensureUnlocked() {
    if (_key == null) throw const VaultLockedException();
  }

  File _fileFor(String id) => File(p.join(_directory.path, '$id.bin'));

  @override
  Future<List<Attachment>> listForItem(String itemId) async {
    _ensureUnlocked();
    final rows =
        await (_db.select(_db.attachmentsTable)
              ..where((t) => t.itemId.equals(itemId) & t.isCurrent.equals(true))
              ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
            .get();
    final key = _vaultKey;
    final result = <Attachment>[];
    for (final row in rows) {
      final a = _toAttachment(row, key);
      if (a != null) result.add(a);
    }
    return result;
  }

  @override
  Future<List<Attachment>> listAll() async {
    _ensureUnlocked();
    final rows = await (_db.select(
      _db.attachmentsTable,
    )..orderBy([(t) => OrderingTerm.asc(t.createdAt)])).get();
    final key = _vaultKey;
    return [for (final row in rows) ?_toAttachment(row, key)];
  }

  @override
  Future<List<Attachment>> listByIds(Iterable<String> ids) async {
    _ensureUnlocked();
    final rows =
        await (_db.select(_db.attachmentsTable)
              ..where((t) => t.id.isIn(ids.toSet()))
              ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
            .get();
    final key = _vaultKey;
    return [for (final row in rows) ?_toAttachment(row, key)];
  }

  @override
  Future<void> deleteFiles(Iterable<String> attachmentIds) async {
    for (final id in attachmentIds) {
      await _deleteQuietly(_fileFor(id));
    }
  }

  @override
  Future<Attachment> add({
    required String itemId,
    required String name,
    required Stream<List<int>> source,
    void Function(int bytesRead)? onProgress,
    String? id,
    DateTime? createdAt,
    bool current = true,
  }) async {
    _ensureUnlocked();
    final attachmentId = id ?? _newId();
    final mimeType = mimeTypeForName(name);
    final part = File(p.join(_directory.path, '$attachmentId.part'));
    final file = _fileFor(attachmentId);
    final fileKey = _cipher.generateFileKey();
    var size = 0;
    try {
      await _directory.create(recursive: true);
      final sink = part.openWrite();
      var failed = false;
      try {
        await sink.addStream(
          _cipher.encrypt(
            source,
            fileKey,
            maxBytes: maxBytes,
            onProgress: (n) {
              size = n;
              onProgress?.call(n);
            },
          ),
        );
      } catch (_) {
        failed = true;
        rethrow;
      } finally {
        try {
          await sink.close();
        } on FileSystemException {
          // After a failed addStream the sink is already closed; keep the
          // original error instead of this follow-up one.
          if (!failed) rethrow;
        }
      }
      // Rename only once fully written: no half-encrypted files.
      await part.rename(file.path);

      final key = _vaultKey; // may have locked while encrypting
      final wrapped = _cipher.wrapFileKey(
        fileKey: fileKey,
        vaultKey: key,
        attachmentId: attachmentId,
      );
      final meta = _metaCipher.encrypt(
        json: {
          'v': _metaVersion,
          'name': name,
          'mimeType': mimeType,
          'size': size,
        },
        itemId: attachmentId,
        vaultKey: key,
      );
      final created = (createdAt ?? _clock()).toUtc();
      await _db
          .into(_db.attachmentsTable)
          .insert(
            AttachmentsTableCompanion.insert(
              id: attachmentId,
              itemId: itemId,
              wrappedKey: wrapped.toBytes(),
              meta: meta.toBytes(),
              createdAt: created,
              isCurrent: Value(current),
            ),
          );
      return Attachment(
        id: attachmentId,
        itemId: itemId,
        name: name,
        mimeType: mimeType,
        size: size,
        createdAt: created,
        isCurrent: current,
      );
    } catch (_) {
      await _deleteQuietly(part);
      await _deleteQuietly(file);
      rethrow;
    } finally {
      fileKey.dispose();
    }
  }

  @override
  Future<Uint8List> open(String attachmentId) async {
    _ensureUnlocked();
    final row = await (_db.select(
      _db.attachmentsTable,
    )..where((t) => t.id.equals(attachmentId))).getSingleOrNull();
    if (row == null) throw ItemNotFoundException(attachmentId);
    final file = _fileFor(attachmentId);
    if (!file.existsSync()) throw AttachmentMissingException(attachmentId);

    final fileKey = _cipher.unwrapFileKey(
      wrapped: WrappedKey.fromBytes(row.wrappedKey),
      vaultKey: _vaultKey,
      attachmentId: attachmentId,
    );
    try {
      return await _cipher.decrypt(file.openRead(), fileKey);
    } finally {
      fileKey.dispose();
    }
  }

  @override
  Future<void> delete(String attachmentId) async {
    _ensureUnlocked();
    await (_db.delete(
      _db.attachmentsTable,
    )..where((t) => t.id.equals(attachmentId))).go();
    await _deleteQuietly(_fileFor(attachmentId));
  }

  @override
  Future<void> deleteAllForItem(String itemId) async {
    _ensureUnlocked();
    final rows = await (_db.select(
      _db.attachmentsTable,
    )..where((t) => t.itemId.equals(itemId))).get();
    await (_db.delete(
      _db.attachmentsTable,
    )..where((t) => t.itemId.equals(itemId))).go();
    for (final row in rows) {
      await _deleteQuietly(_fileFor(row.id));
    }
  }

  Attachment? _toAttachment(AttachmentRow row, SecureKey key) {
    try {
      final json = _metaCipher.decrypt(
        item: EncryptedItem.fromBytes(row.meta),
        itemId: row.id,
        vaultKey: key,
      );
      if (json['v'] != _metaVersion) return null;
      return Attachment(
        id: row.id,
        itemId: row.itemId,
        name: json['name']! as String,
        mimeType: json['mimeType']! as String,
        size: json['size']! as int,
        createdAt: row.createdAt,
        isCurrent: row.isCurrent,
      );
    } on CryptoException {
      return null;
    } on TypeError {
      return null;
    }
  }

  static Future<void> _deleteQuietly(File file) async {
    try {
      if (file.existsSync()) await file.delete();
    } on FileSystemException {
      // Best effort: the file is ciphertext either way.
    }
  }
}
