import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' show Rect;

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:arken/features/items/presentation/controllers/attachment_export_actions.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sodium/sodium_sumo.dart';

import 'package:arken/core/crypto/crypto.dart';
import 'package:arken/core/database/meta_database.dart';
import 'package:arken/core/database/database_provider.dart';
import 'package:arken/core/providers/no_retry.dart';
import 'package:arken/core/security/clipboard_provider.dart';
import 'package:arken/core/security/clipboard_service.dart';
import 'package:arken/core/theme/arken_theme.dart';
import 'package:arken/core/theme/theme_mode_controller.dart';
import 'package:arken/features/auth/data/recovery_kit_document.dart';
import 'package:arken/features/auth/domain/biometric_key_store.dart';
import 'package:arken/features/auth/domain/vault_meta.dart';
import 'package:arken/features/auth/presentation/controllers/auth_providers.dart';
import 'package:arken/features/auth/presentation/controllers/recovery_kit_actions.dart';
import 'package:arken/features/auth/presentation/controllers/vault_controller.dart';
import 'package:arken/features/auth/presentation/controllers/vault_setup_controller.dart';
import 'package:arken/features/backup/data/backup_files.dart';
import 'package:arken/features/backup/data/backup_service.dart';
import 'package:arken/features/items/data/attachment_picker.dart';
import 'package:arken/features/items/data/item_providers.dart';
import 'package:arken/features/items/presentation/controllers/attachments_controller.dart';
import 'package:arken/features/items/domain/vault_item.dart';
import 'package:arken/features/items/presentation/controllers/items_controller.dart';

/// In-memory stand-in for the platform biometric store.
class FakeBiometricKeyStore implements BiometricKeyStore {
  FakeBiometricKeyStore(this._sodium);

  final Sodium _sodium;
  final _keys = <String, Uint8List>{};

  bool available = true;

  /// Whether the next biometric prompt succeeds.
  bool approve = true;

  /// Simulates re-enrolled biometrics invalidating the stored key.
  bool invalidated = false;

  bool hasKey(String vaultId) => _keys.containsKey(vaultId);

  @override
  Future<BiometricAvailability> availability() async => available
      ? const BiometricAvailability.available(BiometricKind.fingerprint)
      : const BiometricAvailability.unavailable();

  @override
  Future<bool> store({
    required String vaultId,
    required SecureKey vaultKey,
  }) async {
    if (!approve) return false;
    _keys[vaultId] = vaultKey.extractBytes();
    return true;
  }

  @override
  Future<SecureKey?> read({required String vaultId}) async {
    final bytes = _keys[vaultId];
    if (invalidated || bytes == null) {
      throw const BiometricKeyInvalidatedException();
    }
    if (!approve) return null;
    return _sodium.secureCopy(bytes);
  }

  @override
  Future<void> clear({required String vaultId}) async => _keys.remove(vaultId);
}

/// Records clipboard writes instead of touching the system clipboard.
class FakeClipboard implements ClipboardWriter {
  final writes = <String>[];
  String get current => writes.isEmpty ? '' : writes.last;

  @override
  Future<void> write(String text) async => writes.add(text);

  @override
  Future<void> clear() async => writes.add('');
}

/// Returns queued files instead of opening a system dialog.
class FakeAttachmentPicker implements AttachmentPicker {
  final queue = <PickedAttachment>[];
  var cleanups = 0;

  /// Queues an in-memory file for the next [pick].
  void add(String name, List<int> bytes) => queue.add(
    PickedAttachment(
      name: name,
      size: bytes.length,
      openRead: () => Stream.value(bytes),
    ),
  );

  @override
  Future<List<PickedAttachment>> pick() async {
    final files = List.of(queue);
    queue.clear();
    return files;
  }

  @override
  Future<void> cleanup() async => cleanups++;
}

/// Records saved / shared attachment copies instead of opening dialogs.
class FakeAttachmentExporter implements AttachmentExporter {
  final saved = <(String, List<int>)>[];
  final shared = <(String, String, List<int>)>[];
  var sweeps = 0;

  @override
  Future<bool> save({required String name, required Uint8List bytes}) async {
    saved.add((name, List.of(bytes)));
    return true;
  }

  @override
  Future<bool> share({
    required String name,
    required String mimeType,
    required Uint8List bytes,
    Rect? origin,
  }) async {
    shared.add((name, mimeType, List.of(bytes)));
    return true;
  }

  @override
  Future<void> sweep({Duration olderThan = Duration.zero}) async => sweeps++;
}

/// Writes exports into a folder, like the desktop folder picker.
class FolderDestination implements BackupDestination {
  FolderDestination(this.dir);
  final Directory dir;

  @override
  Future<File?> chooseFile(String suggestedName) async {
    dir.createSync(recursive: true);
    return File('${dir.path}/$suggestedName');
  }

  @override
  Future<String?> finish(File file) async => dir.path;
}

/// Returns [next] instead of opening a file dialog.
class FakeBackupFilePicker implements BackupFilePicker {
  File? next;
  var cleanups = 0;

  @override
  Future<File?> pick() async => next;

  @override
  Future<void> cleanup() async => cleanups++;
}

/// Records Recovery Kit PDFs instead of opening save / print dialogs.
class FakeRecoveryKitExporter implements RecoveryKitExporter {
  final saved = <Uint8List>[];
  final printed = <Uint8List>[];

  /// Whether the dialog "succeeds" (false = the user cancelled).
  bool accept = true;

  @override
  Future<bool> save(Uint8List pdf) async {
    saved.add(Uint8List.fromList(pdf));
    return accept;
  }

  @override
  Future<bool> print(Uint8List pdf) async {
    printed.add(Uint8List.fromList(pdf));
    return accept;
  }
}

/// Real libsodium + in-memory database + fake biometrics, with fast KDF
/// params. One per test.
class TestEnv {
  TestEnv._(this.sodium, this.db, this.biometrics, this.directory, this.prefs);

  static Future<TestEnv> create({
    Map<String, Object> preferences = const {},
  }) async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final sodium = await SodiumSumoInit.init();
    SharedPreferences.setMockInitialValues(preferences);
    return TestEnv._(
      sodium,
      MetaDatabase(NativeDatabase.memory()),
      FakeBiometricKeyStore(sodium),
      Directory.systemTemp.createTempSync('arken_test_'),
      await SharedPreferences.getInstance(),
    );
  }

  /// In-memory shared_preferences (theme mode).
  final SharedPreferences prefs;

  final SodiumSumo sodium;
  final MetaDatabase db;
  final FakeBiometricKeyStore biometrics;
  final clipboard = FakeClipboard();
  final picker = FakeAttachmentPicker();
  final backupPicker = FakeBackupFilePicker();
  final kitExporter = FakeRecoveryKitExporter();
  final attachmentExporter = FakeAttachmentExporter();
  late final exports = Directory('${directory.path}/exports');

  /// Fixed "now" for greetings, expiry and "recent" (a Saturday afternoon).
  static final now = DateTime(2026, 11, 28, 14, 30);

  /// Stands in for the app support directory; vault databases are real
  /// SQLCipher files in here.
  final Directory directory;

  List<Override> overrides({VaultMeta? meta}) => [
    sodiumProvider.overrideWithValue(sodium),
    metaDatabaseProvider.overrideWithValue(db),
    appSupportDirectoryProvider.overrideWithValue(directory),
    initialVaultMetaProvider.overrideWithValue(meta),
    biometricKeyStoreProvider.overrideWithValue(biometrics),
    kdfParamsProvider.overrideWithValue(KdfParams.interactive),
    googleFontsProvider.overrideWithValue(false),
    sharedPreferencesProvider.overrideWithValue(prefs),
    clipboardWriterProvider.overrideWithValue(clipboard),
    attachmentPickerProvider.overrideWithValue(picker),
    backupFilePickerProvider.overrideWithValue(backupPicker),
    backupDestinationProvider.overrideWithValue(FolderDestination(exports)),
    clockProvider.overrideWithValue(() => now),
    recoveryKitExporterProvider.overrideWithValue(kitExporter),
    attachmentExporterProvider.overrideWithValue(attachmentExporter),
  ];

  ProviderContainer container({VaultMeta? meta}) {
    final c = ProviderContainer(
      retry: noRetry,
      overrides: overrides(meta: meta),
    );
    addTearDown(c.dispose);
    return c;
  }

  /// Runs the full setup flow with [password] and returns the stored meta
  /// plus the recovery key that was shown.
  Future<(VaultMeta, String)> createVault(String password) async {
    final c = container();
    final setup = c.read(vaultSetupProvider.notifier);
    await setup.start(password);
    final recovery = c.read(vaultSetupProvider)!.recoveryKey.toDisplayString();
    await setup.complete();
    return (c.read(vaultControllerProvider).meta!, recovery);
  }

  /// Creates a vault, unlocks it and adds [items]. Returns the container,
  /// ready to hand to `pumpArkenApp`.
  Future<ProviderContainer> unlockedWith(
    List<(String templateId, ItemContent content)> items, {
    String password = 'Coffee at 7am, always!',
  }) async {
    final (meta, _) = await createVault(password);
    final c = container(meta: meta);
    await c.read(vaultControllerProvider.notifier).unlockWithPassword(password);
    final repo = c.read(itemRepositoryProvider);
    for (final (templateId, content) in items) {
      await repo.create(templateId: templateId, content: content);
    }
    return c;
  }

  Future<void> dispose() async {
    await db.close();
    try {
      directory.deleteSync(recursive: true);
    } on FileSystemException {
      // A background isolate may still hold a file open on Windows.
    }
  }
}
