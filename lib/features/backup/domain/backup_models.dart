import 'package:meta/meta.dart';

/// Which password protects a backup (stored in the header).
enum BackupPasswordKind {
  master(1),
  separate(2);

  const BackupPasswordKind(this.code);
  final int code;

  static BackupPasswordKind? fromCode(int code) {
    for (final k in values) {
      if (k.code == code) return k;
    }
    return null;
  }
}

enum RestoreMode {
  /// Add missing items; where both have an item, keep the newer one.
  merge,

  /// Make the vault exactly match the backup.
  replace,
}

/// Not an ARKEN backup, an unsupported version, or a malformed header.
class BackupFormatException implements Exception {
  const BackupFormatException(this.message);
  final String message;

  @override
  String toString() => 'BackupFormatException: $message';
}

/// The password doesn't open this backup.
class BackupWrongPasswordException implements Exception {
  const BackupWrongPasswordException();
}

/// The backup opened but is damaged, truncated, or fails its manifest.
class BackupCorruptException implements Exception {
  const BackupCorruptException(this.message);
  final String message;

  @override
  String toString() => 'BackupCorruptException: $message';
}

/// The master password typed for a master-password backup is wrong.
class WrongMasterPasswordException implements Exception {
  const WrongMasterPasswordException();
}

/// What a verified backup contains (shown before restoring).
@immutable
class BackupPreview {
  const BackupPreview({
    required this.createdAt,
    required this.platform,
    required this.itemCount,
    required this.trashedItemCount,
    required this.attachmentCount,
    required this.attachmentBytes,
    required this.categoryCount,
    required this.passwordKind,
  });

  final DateTime createdAt;
  final String platform;

  /// Items not in the trash.
  final int itemCount;
  final int trashedItemCount;
  final int attachmentCount;
  final int attachmentBytes;
  final int categoryCount;
  final BackupPasswordKind passwordKind;
}

/// Result of a finished export.
@immutable
class BackupResult {
  const BackupResult({
    required this.fileName,
    required this.location,
    required this.bytes,
    required this.itemCount,
    required this.attachmentCount,
  });

  final String fileName;

  /// Human-readable place it was saved (folder path or "Saved").
  final String location;
  final int bytes;
  final int itemCount;
  final int attachmentCount;
}

/// Result of a finished restore.
@immutable
class RestoreResult {
  const RestoreResult({
    required this.itemsAdded,
    required this.itemsUpdated,
    required this.attachmentsAdded,
  });

  final int itemsAdded;
  final int itemsUpdated;
  final int attachmentsAdded;
}
