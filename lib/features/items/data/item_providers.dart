import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import 'package:arken/core/crypto/crypto.dart';
import 'package:arken/core/database/database_provider.dart';
import 'package:arken/features/auth/presentation/controllers/vault_controller.dart';
import 'package:arken/features/items/domain/attachment_repository.dart';
import 'package:arken/features/items/domain/item_repository.dart';

import 'drift_attachment_repository.dart';
import 'drift_item_repository.dart';
import 'drift_template_repository.dart';

final templateRepositoryProvider = Provider<TemplateRepository>(
  (ref) => DriftTemplateRepository(ref.watch(vaultDatabaseProvider)),
);

/// Random 128-bit item ids (hex) from libsodium's CSPRNG.
final itemIdGeneratorProvider = Provider<String Function()>((ref) {
  final sodium = ref.watch(sodiumProvider);
  return () => sodium.bin2hex(sodium.randombytes.buf(16));
});

/// Item CRUD for the current unlock session. Rebuilt on every unlock;
/// disposed (key copy and decrypted cache wiped) the moment the vault locks.
final itemRepositoryProvider = Provider<ItemRepository>((ref) {
  final db = ref.watch(vaultDatabaseProvider);
  final vaultKey = ref.read(vaultControllerProvider).vaultKey;
  if (vaultKey == null) throw const VaultLockedException();

  final repo = DriftItemRepository(
    db: db,
    cipher: ref.watch(itemCipherProvider),
    vaultKey: vaultKey.copy(),
    templates: ref.watch(templateRepositoryProvider),
    newId: ref.watch(itemIdGeneratorProvider),
    beforePurge: ref.watch(attachmentRepositoryProvider).deleteAllForItem,
    onAttachmentsOrphaned: ref.watch(attachmentRepositoryProvider).deleteFiles,
  );
  ref.read(vaultControllerProvider.notifier).onSessionEnd(repo.dispose);
  ref.onDispose(repo.dispose);
  return repo;
});

/// Encrypted attachment files for the current unlock session, stored under
/// `<app support>/attachments/<vaultId>/`. Disposed the moment the vault
/// locks.
final attachmentRepositoryProvider = Provider<AttachmentRepository>((ref) {
  final db = ref.watch(vaultDatabaseProvider);
  final vault = ref.read(vaultControllerProvider);
  final vaultKey = vault.vaultKey;
  final vaultId = vault.meta?.vaultId;
  if (vaultKey == null || vaultId == null) throw const VaultLockedException();

  final root = ref.watch(appSupportDirectoryProvider).path;
  final repo = DriftAttachmentRepository(
    db: db,
    cipher: ref.watch(attachmentCipherProvider),
    metaCipher: ref.watch(attachmentMetaCipherProvider),
    vaultKey: vaultKey.copy(),
    directory: Directory(p.join(root, 'attachments', vaultId)),
    newId: ref.watch(itemIdGeneratorProvider),
  );
  ref.read(vaultControllerProvider.notifier).onSessionEnd(repo.dispose);
  ref.onDispose(repo.dispose);
  return repo;
});
