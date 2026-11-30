import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:arken/core/security/auto_lock.dart';

import 'package:arken/features/items/data/attachment_picker.dart';
import 'package:arken/features/items/data/item_providers.dart';
import 'package:arken/features/items/domain/attachment.dart';
import 'package:arken/features/items/presentation/controllers/items_controller.dart';

export 'items_controller.dart' show itemAttachmentsProvider;

/// The platform file picker. Overridden with a fake in tests.
final attachmentPickerProvider = Provider<AttachmentPicker>(
  (ref) => const FilePickerAttachmentPicker(),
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

  /// Encrypts [files] for [itemId] without making them part of the item
  /// yet (see `ItemsController.save(addAttachmentIds: …)`), then wipes the
  /// picker's plaintext copies. Returns the staged ids and the names that
  /// could not be encrypted.
  Future<({List<String> ids, List<String> failed})> stage(
    String itemId,
    List<PickedAttachment> files, {
    bool current = false,
  }) async {
    final repo = _ref.read(attachmentRepositoryProvider);
    final ids = <String>[];
    final failed = <String>[];
    try {
      for (final f in files) {
        try {
          final a = await repo.add(
            itemId: itemId,
            name: f.name,
            source: f.openRead(),
            current: current,
          );
          ids.add(a.id);
        } on Exception {
          failed.add(f.name);
        }
      }
    } finally {
      await _ref.read(attachmentPickerProvider).cleanup();
    }
    return (ids: ids, failed: failed);
  }

  /// Deletes staged attachments that were never attached (save failed).
  Future<void> discardStaged(List<String> ids) async {
    final repo = _ref.read(attachmentRepositoryProvider);
    for (final id in ids) {
      await repo.delete(id);
    }
  }

  /// Attaches [files] to [itemId]. For an existing item this is an edit:
  /// the previous version (without the files) goes into history. A brand
  /// new item ([newItem]) gets them directly, without history.
  /// Returns the names that could not be attached.
  Future<List<String>> attach(
    String itemId,
    List<PickedAttachment> files, {
    bool newItem = false,
  }) async {
    final staged = await stage(itemId, files, current: newItem);
    if (newItem || staged.ids.isEmpty) {
      _ref.invalidate(itemAttachmentsProvider(itemId));
      return staged.failed;
    }
    try {
      final item = await _ref.read(itemRepositoryProvider).getById(itemId);
      if (item == null) throw StateError('Item $itemId is gone');
      await _ref
          .read(itemsControllerProvider.notifier)
          .save(item, item.content, addAttachmentIds: staged.ids);
    } catch (_) {
      await discardStaged(staged.ids);
      rethrow;
    }
    return staged.failed;
  }

  /// Removes [attachment] from its item's current version. The file stays
  /// while the history entry created by this change still needs it.
  Future<void> delete(Attachment attachment) async {
    final item = await _ref
        .read(itemRepositoryProvider)
        .getById(attachment.itemId);
    if (item == null) {
      await _ref.read(attachmentRepositoryProvider).delete(attachment.id);
    } else {
      await _ref
          .read(itemsControllerProvider.notifier)
          .save(item, item.content, removeAttachmentIds: [attachment.id]);
    }
    _ref.invalidate(itemAttachmentsProvider(attachment.itemId));
  }
}
