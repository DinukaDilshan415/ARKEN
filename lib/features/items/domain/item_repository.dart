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

  /// Saves [content] over [item]. Throws [StaleItemException] if the stored
  /// revision differs from `item.revision`.
  Future<VaultItem> update(VaultItem item, ItemContent content);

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
}
