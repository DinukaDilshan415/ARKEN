import 'item_history.dart';
import 'item_template.dart';
import 'vault_item.dart';

/// Thrown when the vault was locked while an operation was in flight, or
/// a repository is used after lock.
class VaultLockedException implements Exception {
  const VaultLockedException();

  @override
  String toString() => 'VaultLockedException';
}

class ItemNotFoundException implements Exception {
  const ItemNotFoundException(this.id);
  final String id;

  @override
  String toString() => 'ItemNotFoundException($id)';
}

/// The item changed since it was read (its revision moved on).
class StaleItemException implements Exception {
  const StaleItemException(
    this.id, {
    required this.expected,
    required this.actual,
  });
  final String id;
  final int expected;
  final int actual;

  @override
  String toString() =>
      'StaleItemException($id: expected revision $expected, found $actual)';
}

/// Missing title, unknown template or missing required fields.
class ItemValidationException implements Exception {
  const ItemValidationException(this.message, {this.missingFields = const []});
  final String message;
  final List<String> missingFields;

  @override
  String toString() => 'ItemValidationException: $message $missingFields';
}

/// Encrypted CRUD for vault items. Implementations decrypt only in memory.
abstract interface class ItemRepository {
  /// Live items (or also trashed ones), newest first.
  Future<List<VaultItem>> getAll({bool includeDeleted = false});

  /// Trashed items, most recently deleted first.
  Future<List<VaultItem>> getTrash();

  /// Null if no item has [id] (trashed items are returned).
  Future<VaultItem?> getById(String id);

  Future<VaultItem> create({
    required String templateId,
    required ItemContent content,
  });

  /// Saves [content] over [item]. Same as [updateItem] without attachment
  /// changes.
  Future<VaultItem> update(VaultItem item, ItemContent content);

  /// Saves [content] over [item] and changes which attachments belong to
  /// the current version, in one transaction:
  /// read current → store it as a history entry → update the item → keep
  /// only the newest [ItemHistory.maxVersions] entries.
  ///
  /// [addAttachmentIds] are staged attachments (see
  /// `AttachmentRepository.add(current: false)`) that become current;
  /// [removeAttachmentIds] stop being current (their files are kept while a
  /// history entry still needs them).
  ///
  /// Nothing is recorded when neither the content (favourite aside) nor the
  /// attachments change. Throws [StaleItemException] if the stored revision
  /// differs from `item.revision`.
  Future<VaultItem> updateItem(
    VaultItem item,
    ItemContent content, {
    Iterable<String> addAttachmentIds = const [],
    Iterable<String> removeAttachmentIds = const [],
  });

  /// Previous versions of [itemId], newest first.
  Future<List<ItemVersion>> history(String itemId);

  /// Makes [versionId] the current version of [item]. The current version
  /// is stored in history first, so a restore can itself be undone.
  Future<VaultItem> restoreVersion(VaultItem item, String versionId);

  /// Deletes one history entry (and files only it needed).
  Future<void> deleteVersion(String versionId);

  /// Deletes every history entry of [itemId].
  Future<void> clearHistory(String itemId);

  /// Moves the item to the trash (soft delete).
  Future<VaultItem> delete(String id);

  /// Takes the item out of the trash.
  Future<VaultItem> restore(String id);

  /// Permanently removes the item.
  Future<void> purge(String id);

  /// In-memory search over decrypted live items. See `searchItems`.
  Future<List<VaultItem>> search(String query, {String? templateId});
}

/// Item templates (built-in and custom).
abstract interface class TemplateRepository {
  Future<List<ItemTemplate>> getAll();
  Future<ItemTemplate?> getById(String id);

  /// Adds a custom template (`isBuiltIn` must be false), after every
  /// existing one.
  Future<ItemTemplate> create(ItemTemplate template);

  /// Saves a custom template's name, icon and fields. Built-ins can't be
  /// changed (they are re-seeded on every open).
  Future<ItemTemplate> update(ItemTemplate template);

  /// Items using the template, including trashed ones.
  Future<int> itemCount(String templateId);

  /// Removes a custom template. Throws [TemplateInUseException] while any
  /// item (even a trashed one) uses it.
  Future<void> delete(String templateId);
}

/// A template can't be deleted while items use it.
class TemplateInUseException implements Exception {
  const TemplateInUseException(this.itemCount);
  final int itemCount;

  @override
  String toString() => 'TemplateInUseException($itemCount items)';
}
