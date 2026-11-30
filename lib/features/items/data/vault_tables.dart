import 'package:drift/drift.dart';

/// Item templates (built-in and custom). Definitions are not secret; the
/// whole database is SQLCipher-encrypted anyway.
@DataClassName('TemplateRow')
class TemplatesTable extends Table {
  @override
  String get tableName => 'templates';

  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get icon => text()();

  /// JSON list of `TemplateField.toJson()`.
  TextColumn get fieldsJson => text().named('fields')();
  BoolColumn get isBuiltIn => boolean()();
  IntColumn get sortOrder => integer()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Vault items. Everything the user typed lives in [payload], encrypted
/// with the vault key (XChaCha20-Poly1305, item id bound as AD). Only
/// bookkeeping columns are stored in the clear (inside SQLCipher).
@DataClassName('ItemRow')
@TableIndex(name: 'items_template_id', columns: {#templateId})
class ItemsTable extends Table {
  @override
  String get tableName => 'items';

  TextColumn get id => text()();
  TextColumn get templateId => text().references(TemplatesTable, #id)();

  /// `EncryptedItem.toBytes()` of `ItemContent.toJson()`.
  BlobColumn get payload => blob()();

  /// 1 on insert, +1 on every change. Used for optimistic concurrency.
  IntColumn get revision => integer()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  /// Non-null while the item is in the trash.
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Encrypted file attachments. The file bytes live in
/// `attachments/<vaultId>/<id>.bin` (secretstream under a per-file key);
/// this row holds that key wrapped with the vault key and the encrypted
/// metadata (name, type, size).
@DataClassName('AttachmentRow')
@TableIndex(name: 'attachments_item_id', columns: {#itemId})
class AttachmentsTable extends Table {
  @override
  String get tableName => 'attachments';

  TextColumn get id => text()();
  TextColumn get itemId =>
      text().references(ItemsTable, #id, onDelete: KeyAction.cascade)();

  /// `WrappedKey.toBytes()` of the per-file secretstream key.
  BlobColumn get wrappedKey => blob()();

  /// `EncryptedItem.toBytes()` of `{name, mimeType, size}`.
  BlobColumn get meta => blob()();
  DateTimeColumn get createdAt => dateTime()();

  /// False once the file is no longer part of the item's current version
  /// (replaced or removed) but a history entry still needs it, or while a
  /// new file is staged before the save that attaches it.
  BoolColumn get isCurrent => boolean().withDefault(const Constant(true))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Previous versions of items (at most `ItemHistory.maxVersions` per item).
///
/// [payload] is the full previous `ItemContent` and [changedFields] the
/// labels that changed, both encrypted with the vault key (history id
/// bound as associated data). Nothing readable is stored in the clear.
@DataClassName('ItemHistoryRow')
@TableIndex(name: 'item_history_item_id', columns: {#itemId})
class ItemHistoryTable extends Table {
  @override
  String get tableName => 'item_history';

  TextColumn get id => text()();
  TextColumn get itemId =>
      text().references(ItemsTable, #id, onDelete: KeyAction.cascade)();

  /// 1, 2, 3… per item.
  IntColumn get versionNumber => integer()();

  /// `EncryptedItem.toBytes()` of the previous `ItemContent.toJson()`.
  BlobColumn get payload => blob().named('encrypted_payload')();

  /// `EncryptedItem.toBytes()` of `{"v": 1, "fields": [labels]}`.
  BlobColumn get changedFields => blob()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// The attachments a history entry had. Lets replaced files survive until
/// no version needs them.
@DataClassName('HistoryAttachmentRow')
@TableIndex(
  name: 'item_history_attachments_attachment_id',
  columns: {#attachmentId},
)
class HistoryAttachmentsTable extends Table {
  @override
  String get tableName => 'item_history_attachments';

  TextColumn get historyId =>
      text().references(ItemHistoryTable, #id, onDelete: KeyAction.cascade)();

  /// Not a foreign key: a restored backup may list the history entry
  /// before its attachment record. Orphans are swept with the entry.
  TextColumn get attachmentId => text()();

  @override
  Set<Column<Object>> get primaryKey => {historyId, attachmentId};
}
