import 'package:drift/drift.dart';
import 'package:sodium/sodium.dart';

import 'package:arken/core/crypto/crypto.dart';
import 'package:arken/core/database/vault_database.dart';
import 'package:arken/features/items/domain/item_repository.dart';
import 'package:arken/features/items/domain/item_search.dart';
import 'package:arken/features/items/domain/vault_item.dart';

/// [ItemRepository] backed by the SQLCipher vault database.
///
/// Payloads are encrypted with [ItemCipher] before they reach drift and
/// decrypted into an in-memory cache, which is wiped by [dispose] (on lock).
/// The repository owns its own copy of the vault key so a lock in the middle
/// of an operation can never leave it using freed key memory.
class DriftItemRepository implements ItemRepository {
  /// Takes ownership of [vaultKey] (pass a copy).
  DriftItemRepository({
    required this._db,
    required this._cipher,
    required SecureKey vaultKey,
    required this._templates,
    required this._newId,
    DateTime Function()? clock,
    this._beforePurge,
  }) : _key = vaultKey,
       _clock = clock ?? DateTime.now;

  final VaultDatabase _db;
  final ItemCipher _cipher;
  final TemplateRepository _templates;
  final String Function() _newId;
  final DateTime Function() _clock;

  /// Runs before an item row is purged (e.g. to delete attachment files).
  final Future<void> Function(String itemId)? _beforePurge;

  SecureKey? _key;
  Map<String, VaultItem>? _cache;
  final _corrupted = <String>{};

  /// Ids of rows that failed to decrypt or parse (tampered or corrupted).
  /// They are skipped instead of making the whole vault unreadable.
  Set<String> get corruptedItemIds => Set.unmodifiable(_corrupted);

  /// Wipes the key copy and decrypted cache. Further calls throw
  /// [VaultLockedException].
  void dispose() {
    _key?.dispose();
    _key = null;
    _cache?.clear();
    _cache = null;
  }

  SecureKey get _vaultKey => _key ?? (throw const VaultLockedException());

  void _ensureUnlocked() {
    if (_key == null) throw const VaultLockedException();
  }

  /// Runs a database call; if the vault locked meanwhile (closing the
  /// database), reports that instead of a low-level connection error.
  Future<T> _guard<T>(Future<T> Function() query) async {
    _ensureUnlocked();
    try {
      return await query();
    } catch (_) {
      _ensureUnlocked();
      rethrow;
    }
  }

  DateTime _now() => _clock().toUtc();

  // ---------------------------------------------------------------- reads

  @override
  Future<List<VaultItem>> getAll({bool includeDeleted = false}) async {
    final items = (await _items()).values
        .where((i) => includeDeleted || !i.isDeleted)
        .toList();
    items.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return items;
  }

  @override
  Future<List<VaultItem>> getTrash() async {
    final items = (await _items()).values.where((i) => i.isDeleted).toList();
    items.sort((a, b) => b.deletedAt!.compareTo(a.deletedAt!));
    return items;
  }

  @override
  Future<VaultItem?> getById(String id) async => (await _items())[id];

  @override
  Future<List<VaultItem>> search(String query, {String? templateId}) async {
    final items = await _items();
    final templates = await _templates.getAll();
    return searchItems(
      items.values,
      query,
      templates: {for (final t in templates) t.id: t},
      templateId: templateId,
    );
  }

  // --------------------------------------------------------------- writes

  @override
  Future<VaultItem> create({
    required String templateId,
    required ItemContent content,
  }) async {
    _ensureUnlocked();
    await _validate(templateId, content);
    final id = _newId();
    final now = _now();
    final payload = _encrypt(id, content);
    await _guard(
      () => _db
          .into(_db.itemsTable)
          .insert(
            ItemsTableCompanion.insert(
              id: id,
              templateId: templateId,
              payload: payload,
              revision: 1,
              createdAt: now,
              updatedAt: now,
            ),
          ),
    );
    final item = VaultItem(
      id: id,
      templateId: templateId,
      content: content,
      revision: 1,
      createdAt: now,
      updatedAt: now,
    );
    _cache?[id] = item;
    return item;
  }

  /// Writes [item] exactly as given (id, revision, timestamps, trash
  /// state), replacing any existing row with that id without touching its
  /// attachments. Used when restoring a backup.
  Future<void> putRestored(VaultItem item) async {
    final template = await _templates.getById(item.templateId);
    if (template == null) {
      throw ItemValidationException('Unknown template "${item.templateId}"');
    }
    final payload = _encrypt(item.id, item.content);
    await _guard(
      () => _db
          .into(_db.itemsTable)
          .insertOnConflictUpdate(
            ItemsTableCompanion.insert(
              id: item.id,
              templateId: item.templateId,
              payload: payload,
              revision: item.revision,
              createdAt: item.createdAt.toUtc(),
              updatedAt: item.updatedAt.toUtc(),
              deletedAt: Value(item.deletedAt?.toUtc()),
            ),
          ),
    );
    _cache = null;
  }

  @override
  Future<VaultItem> update(VaultItem item, ItemContent content) async {
    final current = await _requireItem(item.id);
    if (current.isDeleted) {
      throw const ItemValidationException('Restore the item before editing');
    }
    await _validate(current.templateId, content);
    final now = _now();
    final payload = _encrypt(item.id, content);
    final updated = VaultItem(
      id: item.id,
      templateId: current.templateId,
      content: content,
      revision: item.revision + 1,
      createdAt: current.createdAt,
      updatedAt: now,
    );
    await _compareAndSet(
      item.id,
      expectedRevision: item.revision,
      ItemsTableCompanion(
        payload: Value(payload),
        revision: Value(updated.revision),
        updatedAt: Value(now),
      ),
    );
    _cache?[item.id] = updated;
    return updated;
  }

  @override
  Future<VaultItem> delete(String id) async {
    final current = await _requireItem(id);
    if (current.isDeleted) return current;
    return _setDeleted(current, _now());
  }

  @override
  Future<VaultItem> restore(String id) async {
    final current = await _requireItem(id);
    if (!current.isDeleted) return current;
    return _setDeleted(current, null);
  }

  @override
  Future<void> purge(String id) async {
    _ensureUnlocked();
    await _beforePurge?.call(id);
    await _guard(
      () => (_db.delete(_db.itemsTable)..where((t) => t.id.equals(id))).go(),
    );
    _cache?.remove(id);
    _corrupted.remove(id);
  }

  // -------------------------------------------------------------- helpers

  Future<VaultItem> _setDeleted(VaultItem current, DateTime? deletedAt) async {
    final now = _now();
    final updated = VaultItem(
      id: current.id,
      templateId: current.templateId,
      content: current.content,
      revision: current.revision + 1,
      createdAt: current.createdAt,
      updatedAt: now,
      deletedAt: deletedAt,
    );
    await _compareAndSet(
      current.id,
      expectedRevision: current.revision,
      ItemsTableCompanion(
        revision: Value(updated.revision),
        updatedAt: Value(now),
        deletedAt: Value(deletedAt),
      ),
    );
    _cache?[current.id] = updated;
    return updated;
  }

  /// Writes [changes] only if the row is still at [expectedRevision].
  Future<void> _compareAndSet(
    String id,
    ItemsTableCompanion changes, {
    required int expectedRevision,
  }) async {
    final count = await _guard(
      () =>
          (_db.update(_db.itemsTable)..where(
                (t) => t.id.equals(id) & t.revision.equals(expectedRevision),
              ))
              .write(changes),
    );
    if (count == 1) return;

    final row = await (_db.select(
      _db.itemsTable,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    if (row == null) throw ItemNotFoundException(id);
    // Someone else wrote; drop our cache so the next read is fresh.
    _cache = null;
    throw StaleItemException(
      id,
      expected: expectedRevision,
      actual: row.revision,
    );
  }

  Future<VaultItem> _requireItem(String id) async {
    final item = (await _items())[id];
    if (item == null) throw ItemNotFoundException(id);
    return item;
  }

  Future<void> _validate(String templateId, ItemContent content) async {
    final template = await _templates.getById(templateId);
    if (template == null) {
      throw ItemValidationException('Unknown template "$templateId"');
    }
    if (content.title.trim().isEmpty) {
      throw const ItemValidationException('Title is required');
    }
    final missing = template.missingRequired(content.fields);
    if (missing.isNotEmpty) {
      throw ItemValidationException(
        'Required fields are missing',
        missingFields: missing,
      );
    }
  }

  Uint8List _encrypt(String id, ItemContent content) => _cipher
      .encrypt(json: content.toJson(), itemId: id, vaultKey: _vaultKey)
      .toBytes();

  /// Loads and decrypts every row once, then serves from memory.
  Future<Map<String, VaultItem>> _items() async {
    final cached = _cache;
    if (cached != null) return cached;

    final rows = await _guard(() => _db.select(_db.itemsTable).get());
    final key = _vaultKey; // re-check after the await: may have locked
    final items = <String, VaultItem>{};
    _corrupted.clear();
    for (final row in rows) {
      try {
        final json = _cipher.decrypt(
          item: EncryptedItem.fromBytes(row.payload),
          itemId: row.id,
          vaultKey: key,
        );
        items[row.id] = VaultItem(
          id: row.id,
          templateId: row.templateId,
          content: ItemContent.fromJson(json),
          revision: row.revision,
          createdAt: row.createdAt,
          updatedAt: row.updatedAt,
          deletedAt: row.deletedAt,
        );
      } on CryptoException {
        _corrupted.add(row.id);
      } on FormatException {
        _corrupted.add(row.id);
      }
    }
    if (_key == null) throw const VaultLockedException();
    return _cache = items;
  }
}
