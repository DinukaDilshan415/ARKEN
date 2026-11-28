import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:arken/core/security/auto_lock.dart';

import 'package:arken/features/items/data/attachment_picker.dart';
import 'package:arken/features/items/data/item_providers.dart';
import 'package:arken/features/items/domain/attachment.dart';

/// The platform file picker. Overridden with a fake in tests.
final attachmentPickerProvider = Provider<AttachmentPicker>(
  (ref) => const FilePickerAttachmentPicker(),
);

/// Decrypted metadata of an item's attachments.
final itemAttachmentsProvider = FutureProvider.family<List<Attachment>, String>(
  (ref, itemId) => ref.watch(attachmentRepositoryProvider).listForItem(itemId),
);

final attachmentActionsProvider = Provider<AttachmentActions>(
  AttachmentActions.new,
);

class AttachmentActions {
  AttachmentActions(this._ref);

  final Ref _ref;

  /// Lets the user pick files. Empty if they cancelled.
  /// The system picker sends ARKEN to the background on mobile; don't let
  /// that trigger "lock on background".
  Future<List<PickedAttachment>> pick() => _ref
      .read(autoLockGuardProvider)
      .run(_ref.read(attachmentPickerProvider).pick);

  /// Encrypts and attaches [files] to [itemId], then wipes the picker's
  /// plaintext copies. Returns the names that could not be attached.
  Future<List<String>> attach(
    String itemId,
    List<PickedAttachment> files,
  ) async {
    final repo = _ref.read(attachmentRepositoryProvider);
    final failed = <String>[];
    try {
      for (final f in files) {
        try {
          await repo.add(itemId: itemId, name: f.name, source: f.openRead());
        } on Exception {
          failed.add(f.name);
        }
      }
    } finally {
      await _ref.read(attachmentPickerProvider).cleanup();
      _ref.invalidate(itemAttachmentsProvider(itemId));
    }
    return failed;
  }

  Future<void> delete(Attachment attachment) async {
    await _ref.read(attachmentRepositoryProvider).delete(attachment.id);
    _ref.invalidate(itemAttachmentsProvider(attachment.itemId));
  }
}
