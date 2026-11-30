import 'package:drift/drift.dart';
import 'package:sodium/sodium.dart';

import 'package:arken/core/crypto/crypto.dart';
import 'package:arken/core/database/vault_database.dart';
import 'package:arken/features/items/domain/item_history.dart';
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
    this._onAttachmentsOrphaned,
  }) : _key = vaultKey,
       _clock = clock ?? DateTime.now,
       _historyCipher = _cipher.forContext(ItemCipher.historyContext),
       _changesCipher = _cipher.forContext(ItemCipher.historyChangesContext);

  final VaultDatabase _db;
  final ItemCipher _cipher;
  final TemplateRepository _templates;
  final String Function() _newId;
  final DateTime Function() _clock;

  /// Runs before an item row is purged (e.g. to delete attachment files).
  final Future<void> Function(String itemId)? _beforePurge;

  /// Deletes the encrypted files of attachment rows that no current item
  /// and no history entry references any more. Called after the
  /// transaction that dropped them has committed.
  final Future<void> Function(List<String> attachmentIds)?
  _onAttachmentsOrphaned;

  final ItemCipher _historyCipher;
  final ItemCipher _changesCipher;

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
  Future<VaultItem> update(VaultItem item, ItemContent content) =>
      updateItem(item, content);

  @override
  Future<VaultItem> updateItem(
    VaultItem item,
    ItemContent content, {
    Iterable<String> addAttachmentIds = const [],
    Iterable<String> removeAttachmentIds = const [],
  }) async {
    final current = await _requireItem(item.id);
    if (current.isDeleted) {
      throw const ItemValidationException('Restore the item before editing');
    }
    await _validate(current.templateId, content);
    final template = await _templates.getById(current.templateId);
    final adds = addAttachmentIds.toSet();
    final removes = removeAttachmentIds.toSet().difference(adds);

    final orphans = <String>[];
    var result = current;
    await _guard(
      () => _db.transaction(() async {
        final row = await _readRowForWrite(item);
        final before = _decryptContent(row);
        final currentFiles = await _currentAttachmentIds(item.id);
        final added = adds.difference(currentFiles);
        final removed = removes.intersection(currentFiles);
        final filesChanged = added.isNotEmpty || removed.isNotEmpty;
        final contentChanged = !ItemHistory.sameContent(before, content);
        if (!contentChanged &&
            !filesChanged &&
            before.favorite == content.favorite) {
          return; // nothing to save, nothing to remember
        }
        if (contentChanged || filesChanged) {
          await _insertHistory(
            itemId: item.id,
            before: before,
            changedFields: ItemHistory.changedFields(
              before,
              content,
              template: template,
              attachmentsChanged: filesChanged,
            ),
            attachmentIds: currentFiles,
          );
        }
        result = await _writeContent(current, row, content);
        await _setCurrent(item.id, added, current: true);
        await _setCurrent(item.id, removed, current: false);
        orphans
          ..addAll(await _prune(item.id))
          ..addAll(await _sweep(removed));
      }),
    );
    _cache?[item.id] = result;
    await _deleteOrphans(orphans);
    return result;
  }

  @override
  Future<List<ItemVersion>> history(String itemId) async {
    final rows = await _guard(
      () =>
          (_db.select(_db.itemHistoryTable)
                ..where((t) => t.itemId.equals(itemId))
                ..orderBy([
                  (t) => OrderingTerm.desc(t.versionNumber),
                  (t) => OrderingTerm.desc(t.createdAt),
                ]))
              .get(),
    );
    final links = await _guard(
      () => (_db.select(
        _db.historyAttachmentsTable,
      )..where((t) => t.historyId.isIn([for (final r in rows) r.id]))).get(),
    );
    final key = _vaultKey;
    final versions = <ItemVersion>[];
    for (final row in rows) {
      final version = _decryptVersion(row, key, {
        for (final l in links)
          if (l.historyId == row.id) l.attachmentId,
      });
      if (version != null) versions.add(version);
    }
    return versions;
  }

  @override
  Future<VaultItem> restoreVersion(VaultItem item, String versionId) async {
    final current = await _requireItem(item.id);
    if (current.isDeleted) {
      throw const ItemValidationException('Restore the item before editing');
    }
    final template = await _templates.getById(current.templateId);
    final orphans = <String>[];
    var result = current;
    await _guard(
      () => _db.transaction(() async {
        final row = await _readRowForWrite(item);
        final before = _decryptContent(row);
        final version = (await history(item.id))
            .where((v) => v.id == versionId)
            .firstOrNull;
        if (version == null) throw ItemNotFoundException(versionId);
        // Starring is not versioned: keep the current favourite flag.
        final target = version.content.copyWith(favorite: before.favorite);

        final currentFiles = await _currentAttachmentIds(item.id);
        final existing = await _attachmentIdsOfItem(item.id);
        final targetFiles = version.attachmentIds.intersection(existing);
        final dropped = currentFiles.difference(targetFiles);
        final revived = targetFiles.difference(currentFiles);
        final filesChanged = dropped.isNotEmpty || revived.isNotEmpty;
        if (ItemHistory.sameContent(before, target) && !filesChanged) return;

        await _insertHistory(
          itemId: item.id,
          before: before,
          changedFields: ItemHistory.changedFields(
            before,
            target,
            template: template,
            attachmentsChanged: filesChanged,
          ),
          attachmentIds: currentFiles,
        );
        result = await _writeContent(current, row, target);
        await _setCurrent(item.id, revived, current: true);
        await _setCurrent(item.id, dropped, current: false);
        orphans
          ..addAll(await _prune(item.id))
          ..addAll(await _sweep(dropped));
      }),
    );
    _cache?[item.id] = result;
    await _deleteOrphans(orphans);
    return result;
  }

  @override
  Future<void> deleteVersion(String versionId) =>
      _deleteVersions((t) => t.id.equals(versionId));

  @override
  Future<void> clearHistory(String itemId) =>
      _deleteVersions((t) => t.itemId.equals(itemId));

  Future<void> _deleteVersions(
    Expression<bool> Function($ItemHistoryTableTable t) where,
  ) async {
    _ensureUnlocked();
    final orphans = <String>[];
    await _guard(
      () => _db.transaction(() async {
        final rows = await (_db.select(
          _db.itemHistoryTable,
        )..where(where)).get();
        orphans.addAll(await _sweep(await _dropHistory(rows)));
      }),
    );
    await _deleteOrphans(orphans);
  }

  /// Writes a history entry exactly as given (restoring a backup). An entry
  /// with the same id is kept as is (merge by id).
  Future<void> putRestoredVersion(ItemVersion version) async {
    final payload = _historyCipher
        .encrypt(
          json: version.content.toJson(),
          itemId: version.id,
          vaultKey: _vaultKey,
        )
        .toBytes();
    final changes = _encryptChanges(version.id, version.changedFields);
    await _guard(
      () => _db.transaction(() async {
        await _db
            .into(_db.itemHistoryTable)
            .insert(
              ItemHistoryTableCompanion.insert(
                id: version.id,
                itemId: version.itemId,
                versionNumber: version.versionNumber,
                payload: payload,
                changedFields: changes,
                createdAt: version.createdAt.toUtc(),
              ),
              mode: InsertMode.insertOrIgnore,
            );
        for (final a in version.attachmentIds) {
          await _db
              .into(_db.historyAttachmentsTable)
              .insert(
                HistoryAttachmentsTableCompanion.insert(
                  historyId: version.id,
                  attachmentId: a,
                ),
                mode: InsertMode.insertOrIgnore,
              );
        }
      }),
    );
  }

  /// Applies the [ItemHistory.maxVersions] limit to every item and removes
  /// attachments nothing needs any more (after merging a backup).
  Future<void> pruneAllHistory() async {
    _ensureUnlocked();
    final orphans = <String>[];
    await _guard(
      () => _db.transaction(() async {
        final itemIds = await (_db.selectOnly(
          _db.itemHistoryTable,
          distinct: true,
        )..addColumns([_db.itemHistoryTable.itemId])).get();
        for (final r in itemIds) {
          orphans.addAll(await _prune(r.read(_db.itemHistoryTable.itemId)!));
        }
        // Non-current files no version references (e.g. staged leftovers).
        final loose = await (_db.select(
          _db.attachmentsTable,
        )..where((t) => t.isCurrent.equals(false))).get();
        orphans.addAll(await _sweep({for (final a in loose) a.id}));
      }),
    );
    await _deleteOrphans(orphans);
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
      () => _db.transaction(() async {
        final versions = await (_db.select(
          _db.itemHistoryTable,
        )..where((t) => t.itemId.equals(id))).get();
        await _dropHistory(versions);
        await (_db.delete(_db.itemsTable)..where((t) => t.id.equals(id))).go();
      }),
    );
    _cache?.remove(id);
    _corrupted.remove(id);
  }

  // -------------------------------------------------------------- history

  /// The stored row of [item], checked against its revision. Must run
  /// inside the write transaction.
  Future<ItemRow> _readRowForWrite(VaultItem item) async {
    final row = await (_db.select(
      _db.itemsTable,
    )..where((t) => t.id.equals(item.id))).getSingleOrNull();
    if (row == null) throw ItemNotFoundException(item.id);
    if (row.revision != item.revision) {
      _cache = null;
      throw StaleItemException(
        item.id,
        expected: item.revision,
        actual: row.revision,
      );
    }
    return row;
  }

  Future<VaultItem> _writeContent(
    VaultItem current,
    ItemRow row,
    ItemContent content,
  ) async {
    final now = _now();
    final updated = VaultItem(
      id: current.id,
      templateId: current.templateId,
      content: content,
      revision: row.revision + 1,
      createdAt: current.createdAt,
      updatedAt: now,
    );
    await (_db.update(
      _db.itemsTable,
    )..where((t) => t.id.equals(current.id))).write(
      ItemsTableCompanion(
        payload: Value(_encrypt(current.id, content)),
        revision: Value(updated.revision),
        updatedAt: Value(now),
      ),
    );
    return updated;
  }

  Future<void> _insertHistory({
    required String itemId,
    required ItemContent before,
    required List<String> changedFields,
    required Set<String> attachmentIds,
  }) async {
    final id = _newId();
    final max = _db.itemHistoryTable.versionNumber.max();
    final last =
        await (_db.selectOnly(_db.itemHistoryTable)
              ..addColumns([max])
              ..where(_db.itemHistoryTable.itemId.equals(itemId)))
            .map((r) => r.read(max))
            .getSingle();
    await _db
        .into(_db.itemHistoryTable)
        .insert(
          ItemHistoryTableCompanion.insert(
            id: id,
            itemId: itemId,
            versionNumber: (last ?? 0) + 1,
            // Fresh random nonce; bound to this entry's id.
            payload: _historyCipher
                .encrypt(json: before.toJson(), itemId: id, vaultKey: _vaultKey)
                .toBytes(),
            changedFields: _encryptChanges(id, changedFields),
            createdAt: _now(),
          ),
        );
    for (final a in attachmentIds) {
      await _db
          .into(_db.historyAttachmentsTable)
          .insert(
            HistoryAttachmentsTableCompanion.insert(
              historyId: id,
              attachmentId: a,
            ),
          );
    }
  }

  Uint8List _encryptChanges(String historyId, List<String> fields) =>
      _changesCipher
          .encrypt(
            json: {'v': 1, 'fields': fields},
            itemId: historyId,
            vaultKey: _vaultKey,
          )
          .toBytes();

  /// Deletes all but the newest [ItemHistory.maxVersions] entries of
  /// [itemId]. Returns the attachment ids that became orphans.
  Future<List<String>> _prune(String itemId) async {
    final rows =
        await (_db.select(_db.itemHistoryTable)
              ..where((t) => t.itemId.equals(itemId))
              ..orderBy([
                (t) => OrderingTerm.desc(t.versionNumber),
                (t) => OrderingTerm.desc(t.createdAt),
              ]))
            .get();
    if (rows.length <= ItemHistory.maxVersions) return const [];
    final released = await _dropHistory(rows.skip(ItemHistory.maxVersions));
    return _sweep(released);
  }

  /// Deletes history [rows] and their attachment links. Returns the
  /// attachment ids they referenced.
  Future<Set<String>> _dropHistory(Iterable<ItemHistoryRow> rows) async {
    final ids = [for (final r in rows) r.id];
    if (ids.isEmpty) return const {};
    final links = await (_db.select(
      _db.historyAttachmentsTable,
    )..where((t) => t.historyId.isIn(ids))).get();
    await (_db.delete(
      _db.historyAttachmentsTable,
    )..where((t) => t.historyId.isIn(ids))).go();
    await (_db.delete(_db.itemHistoryTable)..where((t) => t.id.isIn(ids))).go();
    return {for (final l in links) l.attachmentId};
  }

  /// Of [candidates], deletes the attachment rows that are neither current
  /// nor referenced by any history entry. Returns their ids so the files
  /// can be deleted after the transaction commits.
  Future<List<String>> _sweep(Iterable<String> candidates) async {
    final deleted = <String>[];
    for (final id in candidates.toSet()) {
      final row = await (_db.select(
        _db.attachmentsTable,
      )..where((t) => t.id.equals(id))).getSingleOrNull();
      if (row == null || row.isCurrent) continue;
      final refs = _db.historyAttachmentsTable.attachmentId.count();
      final count =
          await (_db.selectOnly(_db.historyAttachmentsTable)
                ..addColumns([refs])
                ..where(_db.historyAttachmentsTable.attachmentId.equals(id)))
              .map((r) => r.read(refs))
              .getSingle();
      if ((count ?? 0) > 0) continue;
      await (_db.delete(
        _db.attachmentsTable,
      )..where((t) => t.id.equals(id))).go();
      deleted.add(id);
    }
    return deleted;
  }

  Future<Set<String>> _currentAttachmentIds(String itemId) async {
    final rows = await (_db.select(
      _db.attachmentsTable,
    )..where((t) => t.itemId.equals(itemId) & t.isCurrent.equals(true))).get();
    return {for (final r in rows) r.id};
  }

  Future<Set<String>> _attachmentIdsOfItem(String itemId) async {
    final rows = await (_db.select(
      _db.attachmentsTable,
    )..where((t) => t.itemId.equals(itemId))).get();
    return {for (final r in rows) r.id};
  }

  Future<void> _setCurrent(
    String itemId,
    Set<String> ids, {
    required bool current,
  }) async {
    if (ids.isEmpty) return;
    await (_db.update(_db.attachmentsTable)
          ..where((t) => t.id.isIn(ids) & t.itemId.equals(itemId)))
        .write(AttachmentsTableCompanion(isCurrent: Value(current)));
  }

  Future<void> _deleteOrphans(List<String> ids) async {
    if (ids.isEmpty) return;
    await _onAttachmentsOrphaned?.call(ids);
  }

  ItemContent _decryptContent(ItemRow row) => ItemContent.fromJson(
    _cipher.decrypt(
      item: EncryptedItem.fromBytes(row.payload),
      itemId: row.id,
      vaultKey: _vaultKey,
    ),
  );

  ItemVersion? _decryptVersion(
    ItemHistoryRow row,
    SecureKey key,
    Set<String> attachmentIds,
  ) {
    try {
      final content = ItemContent.fromJson(
        _historyCipher.decrypt(
          item: EncryptedItem.fromBytes(row.payload),
          itemId: row.id,
          vaultKey: key,
        ),
      );
      final changes = _changesCipher.decrypt(
        item: EncryptedItem.fromBytes(row.changedFields),
        itemId: row.id,
        vaultKey: key,
      );
      final fields = changes['fields'];
      return ItemVersion(
        id: row.id,
        itemId: row.itemId,
        versionNumber: row.versionNumber,
        content: content,
        changedFields: fields is List ? [for (final f in fields) '$f'] : [],
        createdAt: row.createdAt,
        attachmentIds: attachmentIds,
      );
    } on CryptoException {
      return null; // tampered or corrupted entry: skip it
    } on FormatException {
      return null;
    }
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
