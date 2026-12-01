import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

import 'package:arken/core/crypto/attachment_cipher.dart';

import 'package:arken/features/items/domain/attachment.dart';

/// A file chosen by the user, not yet encrypted.
class PickedAttachment {
  const PickedAttachment({
    required this.name,
    required this.size,
    required this.openRead,
  });

  final String name;
  final int size;

  /// Reads the original (plaintext) file: to preview it, then once more
  /// to encrypt it.
  final Stream<List<int>> Function() openRead;

  String get mimeType => mimeTypeForName(name);

  /// The whole file in memory, for previews. A fresh buffer the caller
  /// owns and should wipe (`fillRange(0, length, 0)`) when done.
  Future<Uint8List> readAll() async {
    // copy: true so wiping the result never touches the source's chunks.
    final builder = BytesBuilder();
    await for (final chunk in openRead()) {
      builder.add(chunk);
      if (builder.length > maxAttachmentBytes) {
        throw const AttachmentTooLargeException(maxAttachmentBytes);
      }
    }
    return builder.takeBytes();
  }
}

/// Lets the user choose PDF/image files. Swappable for tests.
abstract interface class AttachmentPicker {
  Future<List<PickedAttachment>> pick();

  /// Removes any plaintext copies the platform picker made.
  Future<void> cleanup();
}

/// `file_picker`-based picker.
///
/// On Android and iOS the plugin copies picked files into the app's cache
/// directory; [cleanup] deletes those copies once they are encrypted.
class FilePickerAttachmentPicker implements AttachmentPicker {
  const FilePickerAttachmentPicker();

  @override
  Future<List<PickedAttachment>> pick() async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: attachmentExtensions,
      dialogTitle: 'Attach files',
    );
    return [
      for (final f in files)
        PickedAttachment(
          name: f.name,
          size: await f.xFile.length(),
          openRead: f.xFile.openRead,
        ),
    ];
  }

  @override
  Future<void> cleanup() async {
    if (Platform.isAndroid || Platform.isIOS) {
      await FilePicker.clearTemporaryFiles();
    }
  }
}
