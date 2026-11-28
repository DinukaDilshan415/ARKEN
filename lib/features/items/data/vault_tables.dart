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

  @override
  Set<Column<Object>> get primaryKey => {id};
}
