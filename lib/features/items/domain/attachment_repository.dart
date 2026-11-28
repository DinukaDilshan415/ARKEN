import 'dart:typed_data';

import 'attachment.dart';

/// The encrypted file for an attachment is missing from disk.
class AttachmentMissingException implements Exception {
  const AttachmentMissingException(this.id);
  final String id;

  @override
  String toString() => 'AttachmentMissingException($id)';
}

/// Encrypted file attachments. Implementations never write plaintext to
/// disk; [open] returns the decrypted bytes in memory only.
abstract interface class AttachmentRepository {
  /// Attachments of [itemId], oldest first. Unreadable rows are skipped.
  Future<List<Attachment>> listForItem(String itemId);

  /// Every attachment in the vault.
  Future<List<Attachment>> listAll();

  /// Encrypts [source] under a new per-file key and stores it.
  ///
  /// Throws `AttachmentTooLargeException` above `maxAttachmentBytes`.
  Future<Attachment> add({
    required String itemId,
    required String name,
    required Stream<List<int>> source,
    void Function(int bytesRead)? onProgress,

    /// Keep an existing id / time (restoring a backup). New ones otherwise.
    String? id,
    DateTime? createdAt,
  });

  /// Decrypts the attachment into memory. The caller should wipe the
  /// returned buffer (`fillRange(0, length, 0)`) when done.
  Future<Uint8List> open(String attachmentId);

  Future<void> delete(String attachmentId);

  /// Deletes every attachment of [itemId] (used when purging the item).
  Future<void> deleteAllForItem(String itemId);
}
