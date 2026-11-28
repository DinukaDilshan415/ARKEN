import 'dart:io';
import 'dart:typed_data';

import 'package:cross_file/cross_file.dart';
import 'package:file_picker/file_picker.dart';
import 'package:file_picker_platform_interface/file_picker_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

import 'package:arken/features/backup/data/backup_files.dart';
import 'package:arken/features/items/data/attachment_picker.dart';

/// A picked file backed by a real file on disk.
final class _PickedFile extends PlatformFile {
  _PickedFile(this.file);
  final File file;

  @override
  String get name => file.uri.pathSegments.last;
  @override
  Uri get uri => file.uri;
  @override
  XFile get xFile => XFile(file.path);
  @override
  int? lengthSync() => file.lengthSync();
  @override
  Future<int?> length() async => file.lengthSync();
  @override
  Future<Uint8List> readAsBytes() => file.readAsBytes();
  @override
  Stream<Uint8List> readAsByteStream() =>
      file.openRead().map(Uint8List.fromList);
}

/// Scripted file_picker platform.
class _FakePicker extends FilePickerPlatform with MockPlatformInterfaceMixin {
  List<PlatformFile> files = [];
  Uri? directory;
  Uri? savedTo;
  Uint8List? savedBytes;
  String? savedName;
  List<String>? lastExtensions;
  var clears = 0;

  @override
  Future<List<PlatformFile>> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    dynamic Function(FilePickerStatus)? onFileLoading,
    int compressionQuality = 0,
    AndroidOptions androidOptions = const AndroidOptions(),
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    lastExtensions = allowedExtensions;
    return files;
  }

  @override
  Future<Uri?> pickDirectory({
    String? dialogTitle,
    String? initialDirectory,
    AndroidOptions androidOptions = const AndroidOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async => directory;

  @override
  Future<Uri?> saveFile({
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
    String? dialogTitle,
    String? initialDirectory,
    dynamic Function(FilePickerStatus)? onFileSaving,
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    savedName = fileName;
    savedBytes = bytes;
    return savedTo;
  }

  @override
  Future<void> clearTemporaryFiles() async => clears++;
}

void main() {
  late _FakePicker picker;
  late Directory dir;

  setUp(() {
    picker = _FakePicker();
    FilePickerPlatform.instance = picker;
    dir = Directory.systemTemp.createTempSync('arken_pick_');
  });
  tearDown(() => dir.deleteSync(recursive: true));

  group('FolderBackupDestination', () {
    const dest = FolderBackupDestination();

    test('writes into the chosen folder', () async {
      picker.directory = dir.uri;
      final f = await dest.chooseFile('ARKEN_Backup.arken');
      expect(f!.path, '${dir.path}${Platform.pathSeparator}ARKEN_Backup.arken');
      expect(await dest.finish(f), dir.path);
    });

    test('never overwrites: adds (2), (3)…', () async {
      picker.directory = dir.uri;
      File('${dir.path}/b.arken').writeAsStringSync('x');
      File('${dir.path}/b (2).arken.tmp').writeAsStringSync('x');
      final f = await dest.chooseFile('b.arken');
      expect(f!.uri.pathSegments.last, 'b (3).arken');
    });

    test('cancelled or non-file location returns null', () async {
      expect(await dest.chooseFile('b.arken'), isNull);
      picker.directory = Uri.parse('content://tree/primary%3ADownload');
      expect(await dest.chooseFile('b.arken'), isNull);
    });
  });

  group('SaveDialogBackupDestination.finish', () {
    const dest = SaveDialogBackupDestination();

    test(
      'hands the bytes to the save dialog and deletes the staged copy',
      () async {
        final staged = File('${dir.path}/ARKEN.arken')
          ..writeAsBytesSync([1, 2, 3]);
        picker.savedTo = Uri.parse('content://downloads/ARKEN.arken');
        expect(await dest.finish(staged), 'Saved');
        expect(picker.savedName, 'ARKEN.arken');
        expect(picker.savedBytes, [1, 2, 3]);
        expect(staged.existsSync(), isFalse);
      },
    );

    test('cancelled save still deletes the staged copy', () async {
      final staged = File('${dir.path}/ARKEN.arken')..writeAsBytesSync([1]);
      expect(await dest.finish(staged), isNull);
      expect(staged.existsSync(), isFalse);
    });
  });

  group('SystemBackupFilePicker', () {
    const backupPicker = SystemBackupFilePicker();

    test('returns the picked file', () async {
      final f = File('${dir.path}/x.arken')..writeAsStringSync('x');
      picker.files = [_PickedFile(f)];
      expect(p.equals((await backupPicker.pick())!.path, f.path), isTrue);
      if (!Platform.isAndroid && !Platform.isIOS) {
        expect(picker.lastExtensions, ['arken']);
      }
    });

    test('cancel returns null', () async {
      expect(await backupPicker.pick(), isNull);
    });

    test('cleanup only touches mobile temp copies', () async {
      await backupPicker.cleanup();
      expect(picker.clears, Platform.isAndroid || Platform.isIOS ? 1 : 0);
    });
  });

  group('FilePickerAttachmentPicker', () {
    const attachmentPicker = FilePickerAttachmentPicker();

    test('returns name, size and a reader for each file', () async {
      final f = File('${dir.path}/scan.pdf')..writeAsBytesSync([7, 8, 9, 10]);
      picker.files = [_PickedFile(f)];
      final picked = await attachmentPicker.pick();
      expect(picked.single.name, 'scan.pdf');
      expect(picked.single.size, 4);
      final bytes = await picked.single.openRead().expand((c) => c).toList();
      expect(bytes, [7, 8, 9, 10]);
      expect(picker.lastExtensions, contains('pdf'));
    });

    test('cancel returns nothing', () async {
      expect(await attachmentPicker.pick(), isEmpty);
    });
  });
}
