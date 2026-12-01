import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' show Rect;

import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Share copies are kept this long so the receiving app can read them.
const shareCopyLifetime = Duration(minutes: 2);

/// Hands a decrypted attachment to the user: "Save a copy" or the system
/// share sheet. Both are explicit user actions that take the file out of
/// ARKEN's protection; the UI warns before calling them. Swappable for
/// tests.
abstract interface class AttachmentExporter {
  /// Shows a save dialog and writes [bytes]. False if cancelled.
  Future<bool> save({required String name, required Uint8List bytes});

  /// Opens the share sheet with the file. False if dismissed.
  Future<bool> share({
    required String name,
    required String mimeType,
    required Uint8List bytes,
    Rect? origin,
  });

  /// Deletes share copies at least [olderThan] old. Sharing needs a real
  /// file the receiving app reads, possibly after `share` returns, so
  /// copies are swept later: at start-up, on lock and before every share.
  Future<void> sweep({Duration olderThan = Duration.zero});
}

class PlatformAttachmentExporter implements AttachmentExporter {
  const PlatformAttachmentExporter({this.shareRoot});

  /// Where share copies go. Defaults to `<temp>/arken_share`.
  final Future<Directory> Function()? shareRoot;

  Future<Directory> _shareRoot() async =>
      await shareRoot?.call() ??
      Directory(p.join((await getTemporaryDirectory()).path, 'arken_share'));

  @override
  Future<bool> save({required String name, required Uint8List bytes}) async {
    final path = await FilePicker.saveFile(
      dialogTitle: 'Save a copy',
      fileName: name,
      bytes: bytes,
    );
    return path != null;
  }

  @override
  Future<bool> share({
    required String name,
    required String mimeType,
    required Uint8List bytes,
    Rect? origin,
  }) async {
    await sweep();
    // A folder per share keeps the original file name.
    final dir = Directory(
      p.join(
        (await _shareRoot()).path,
        '${DateTime.now().microsecondsSinceEpoch}',
      ),
    );
    await dir.create(recursive: true);
    final file = File(p.join(dir.path, p.basename(name)));
    await file.writeAsBytes(bytes, flush: true);
    final result = await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: mimeType, name: name)],
        sharePositionOrigin: origin,
      ),
    );
    // Gone once the receiving app has had time to read it.
    Timer(
      shareCopyLifetime + const Duration(seconds: 30),
      () => unawaited(sweep(olderThan: shareCopyLifetime)),
    );
    return result.status != ShareResultStatus.dismissed;
  }

  /// When a share copy was written: its newest file (a folder's own time
  /// only counts while it is empty).
  static DateTime _lastModified(FileSystemEntity entry) {
    if (entry is! Directory) return entry.statSync().modified;
    DateTime? newest;
    for (final f in entry.listSync(recursive: true).whereType<File>()) {
      final m = f.statSync().modified;
      if (newest == null || m.isAfter(newest)) newest = m;
    }
    return newest ?? entry.statSync().modified;
  }

  @override
  Future<void> sweep({Duration olderThan = Duration.zero}) async {
    try {
      final root = await _shareRoot();
      if (!root.existsSync()) return;
      final cutoff = DateTime.now().subtract(olderThan);
      for (final entry in root.listSync()) {
        try {
          if (_lastModified(entry).isAfter(cutoff)) continue;
          entry.deleteSync(recursive: true);
        } on FileSystemException {
          // In use (still being read): the next sweep gets it.
        }
      }
    } on Exception {
      // No temp directory (tests, unsupported platform): nothing to sweep.
    }
  }
}
