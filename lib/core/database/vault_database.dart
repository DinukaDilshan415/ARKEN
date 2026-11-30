import 'dart:convert';

import 'package:drift/drift.dart';

import 'package:arken/features/items/data/built_in_templates.dart';
import 'package:arken/features/items/data/vault_tables.dart';

part 'vault_database.g.dart';

/// The vault's contents (templates and items). SQLCipher-encrypted with a
/// key derived from the vault key (see `DatabaseKeyDerivation`), so it can
/// only be opened while the vault is unlocked.
@DriftDatabase(
  tables: [
    TemplatesTable,
    ItemsTable,
    AttachmentsTable,
    ItemHistoryTable,
    HistoryAttachmentsTable,
  ],
)
class VaultDatabase extends _$VaultDatabase {
  VaultDatabase(super.executor);

  /// 1: templates, items. 2: attachments. 3: item history.
  @override
  int get schemaVersion => 3;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => m.createAll(),
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await m.createTable(attachmentsTable);
        await m.createIndex(attachmentsItemId);
      }
      if (from < 3) {
        // A table created above already has the column.
        if (from >= 2) {
          await m.addColumn(attachmentsTable, attachmentsTable.isCurrent);
        }
        await m.createTable(itemHistoryTable);
        await m.createTable(historyAttachmentsTable);
        // Depending on the path, createTable may already add these.
        await customStatement(
          'CREATE INDEX IF NOT EXISTS item_history_item_id '
          'ON item_history (item_id)',
        );
        await customStatement(
          'CREATE INDEX IF NOT EXISTS item_history_attachments_attachment_id '
          'ON item_history_attachments (attachment_id)',
        );
      }
    },
    beforeOpen: (details) => seedBuiltInTemplates(),
  );

  /// Inserts missing built-in templates and refreshes changed ones. Runs on
  /// every open so app updates can improve the built-in definitions.
  Future<void> seedBuiltInTemplates() async {
    final now = DateTime.now().toUtc();
    await batch((b) {
      for (final t in BuiltInTemplates.all) {
        final fields = jsonEncode([for (final f in t.fields) f.toJson()]);
        b.insert(
          templatesTable,
          TemplatesTableCompanion.insert(
            id: t.id,
            name: t.name,
            icon: t.icon,
            fieldsJson: fields,
            isBuiltIn: true,
            sortOrder: t.sortOrder,
            createdAt: now,
            updatedAt: now,
          ),
          onConflict: DoUpdate<$TemplatesTableTable, TemplateRow>(
            (old) => TemplatesTableCompanion(
              name: Value(t.name),
              icon: Value(t.icon),
              fieldsJson: Value(fields),
              isBuiltIn: const Value(true),
              sortOrder: Value(t.sortOrder),
              updatedAt: Value(now),
            ),
            where: (old) =>
                old.name.equals(t.name).not() |
                old.icon.equals(t.icon).not() |
                old.fieldsJson.equals(fields).not() |
                old.sortOrder.equals(t.sortOrder).not() |
                old.isBuiltIn.equals(true).not(),
          ),
        );
      }
    });
  }
}
