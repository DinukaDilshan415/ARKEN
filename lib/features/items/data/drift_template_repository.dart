import 'dart:convert';

import 'package:drift/drift.dart';

import 'package:arken/core/database/vault_database.dart';
import 'package:arken/features/items/domain/item_repository.dart';
import 'package:arken/features/items/domain/item_template.dart';

class DriftTemplateRepository implements TemplateRepository {
  DriftTemplateRepository(this._db);

  final VaultDatabase _db;

  @override
  Future<List<ItemTemplate>> getAll() async {
    final rows =
        await (_db.select(_db.templatesTable)..orderBy([
              (t) => OrderingTerm.asc(t.sortOrder),
              (t) => OrderingTerm.asc(t.name),
            ]))
            .get();
    return rows.map(_toTemplate).toList();
  }

  @override
  Future<ItemTemplate?> getById(String id) async {
    final row = await (_db.select(
      _db.templatesTable,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    return row == null ? null : _toTemplate(row);
  }

  static ItemTemplate _toTemplate(TemplateRow row) => ItemTemplate(
    id: row.id,
    name: row.name,
    icon: row.icon,
    isBuiltIn: row.isBuiltIn,
    sortOrder: row.sortOrder,
    fields: [
      for (final f in jsonDecode(row.fieldsJson) as List)
        TemplateField.fromJson((f as Map).cast<String, Object?>()),
    ],
  );
}
