import 'package:meta/meta.dart';

/// A file attached to a vault item. Name, type and size are decrypted
/// metadata; the file itself is only ever decrypted into memory.
@immutable
class Attachment {
  const Attachment({
    required this.id,
    required this.itemId,
    required this.name,
    required this.mimeType,
    required this.size,
    required this.createdAt,
    this.isCurrent = true,
  });

  final String id;
  final String itemId;
  final String name;
  final String mimeType;

  /// Plaintext size in bytes.
  final int size;
  final DateTime createdAt;

  /// False for files only an older version (history entry) still uses.
  final bool isCurrent;

  bool get isImage => mimeType.startsWith('image/');
  bool get isPdf => mimeType == 'application/pdf';
}

/// Extensions the picker offers, and the types the viewer can show.
const attachmentExtensions = ['pdf', 'jpg', 'jpeg', 'png', 'webp', 'gif'];

/// Largest attachment accepted (decrypted fully into memory to view).
const maxAttachmentBytes = 50 * 1024 * 1024;

String mimeTypeForName(String name) {
  final dot = name.lastIndexOf('.');
  final ext = dot < 0 ? '' : name.substring(dot + 1).toLowerCase();
  return switch (ext) {
    'pdf' => 'application/pdf',
    'jpg' || 'jpeg' => 'image/jpeg',
    'png' => 'image/png',
    'webp' => 'image/webp',
    'gif' => 'image/gif',
    _ => 'application/octet-stream',
  };
}

/// "820 B", "14.2 KB", "3.4 MB".
String formatBytes(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}
