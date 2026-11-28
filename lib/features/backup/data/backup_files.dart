import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Where an export goes. Swappable for tests.
abstract interface class BackupDestination {
  /// The file to write (the writer adds `.tmp` and renames). Null if the
  /// user cancelled.
  Future<File?> chooseFile(String suggestedName);

  /// Called once the file is complete. Returns a user-facing location, or
  /// null if the user cancelled at this point.
  Future<String?> finish(File file);
}

/// Desktop: the user picks a folder and the backup is streamed straight
/// into it.
class FolderBackupDestination implements BackupDestination {
  const FolderBackupDestination();

  @override
  Future<File?> chooseFile(String suggestedName) async {
    final uri = await FilePicker.pickDirectory(
      dialogTitle: 'Choose where to save the backup',
    );
    if (uri == null || uri.scheme != 'file') return null;
    return _unique(Directory(uri.toFilePath()), suggestedName);
  }

  @override
  Future<String?> finish(File file) async => file.parent.path;

  static File _unique(Directory dir, String name) {
    var file = File(p.join(dir.path, name));
    var n = 2;
    while (file.existsSync() || File('${file.path}.tmp').existsSync()) {
      final base = p.basenameWithoutExtension(name);
      file = File(p.join(dir.path, '$base ($n)${p.extension(name)}'));
      n++;
    }
    return file;
  }
}

/// Android/iOS: stream into a private staging file, then hand it to the
/// system save dialog (which needs the bytes) and delete the staged copy.
/// Only ciphertext is ever written.
class SaveDialogBackupDestination implements BackupDestination {
  const SaveDialogBackupDestination();

  @override
  Future<File?> chooseFile(String suggestedName) async {
    final tmp = await getTemporaryDirectory();
    final staging = Directory(p.join(tmp.path, 'arken_export'));
    await staging.create(recursive: true);
    return File(p.join(staging.path, suggestedName));
  }

  @override
  Future<String?> finish(File file) async {
    try {
      final saved = await FilePicker.saveFile(
        fileName: p.basename(file.path),
        bytes: await file.readAsBytes(),
        dialogTitle: 'Save backup',
      );
      return saved == null ? null : 'Saved';
    } finally {
      if (file.existsSync()) await file.delete();
    }
  }
}

BackupDestination platformBackupDestination() =>
    Platform.isAndroid || Platform.isIOS
    ? const SaveDialogBackupDestination()
    : const FolderBackupDestination();

/// Lets the user choose a `.arken` file to restore. Swappable for tests.
abstract interface class BackupFilePicker {
  Future<File?> pick();

  /// Deletes the copy some platforms make of the picked file.
  Future<void> cleanup();
}

class SystemBackupFilePicker implements BackupFilePicker {
  const SystemBackupFilePicker();

  @override
  Future<File?> pick() async {
    // Android can't filter by an unknown extension; the header check
    // rejects anything that isn't a backup.
    final mobile = Platform.isAndroid || Platform.isIOS;
    final files = await FilePicker.pickFiles(
      dialogTitle: 'Choose an ARKEN backup',
      type: mobile ? FileType.any : FileType.custom,
      allowedExtensions: mobile ? null : const ['arken'],
    );
    final path = files.firstOrNull?.path;
    return path == null ? null : File(path);
  }

  @override
  Future<void> cleanup() async {
    if (Platform.isAndroid || Platform.isIOS) {
      await FilePicker.clearTemporaryFiles();
    }
  }
}
