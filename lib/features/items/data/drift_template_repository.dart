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

  @override
  Future<ItemTemplate> create(ItemTemplate template) async {
    if (template.isBuiltIn) {
      throw ArgumentError.value(template.id, 'template', 'is built in');
    }
    final now = DateTime.now().toUtc();
    return _db.transaction(() async {
      final max = _db.templatesTable.sortOrder.max();
      final last = await (_db.selectOnly(
        _db.templatesTable,
      )..addColumns([max])).map((r) => r.read(max)).getSingle();
      final sortOrder = (last ?? 0) + 1;
      await _db
          .into(_db.templatesTable)
          .insert(
            TemplatesTableCompanion.insert(
              id: template.id,
              name: template.name,
              icon: template.icon,
              fieldsJson: _fieldsJson(template),
              isBuiltIn: false,
              sortOrder: sortOrder,
              createdAt: now,
              updatedAt: now,
            ),
          );
      return (await getById(template.id))!;
    });
  }

  @override
  Future<ItemTemplate> update(ItemTemplate template) async {
    final updated =
        await (_db.update(_db.templatesTable)..where(
              (t) => t.id.equals(template.id) & t.isBuiltIn.equals(false),
            ))
            .write(
              TemplatesTableCompanion(
                name: Value(template.name),
                icon: Value(template.icon),
                fieldsJson: Value(_fieldsJson(template)),
                updatedAt: Value(DateTime.now().toUtc()),
              ),
            );
    if (updated == 0) {
      throw StateError('No custom template ${template.id}');
    }
    return (await getById(template.id))!;
  }

  @override
  Future<int> itemCount(String templateId) async {
    final count = _db.itemsTable.id.count();
    return (_db.selectOnly(_db.itemsTable)
          ..addColumns([count])
          ..where(_db.itemsTable.templateId.equals(templateId)))
        .map((r) => r.read(count) ?? 0)
        .getSingle();
  }

  @override
  Future<void> delete(String templateId) => _db.transaction(() async {
    final inUse = await itemCount(templateId);
    if (inUse > 0) throw TemplateInUseException(inUse);
    await (_db.delete(
      _db.templatesTable,
    )..where((t) => t.id.equals(templateId) & t.isBuiltIn.equals(false))).go();
  });

  static String _fieldsJson(ItemTemplate t) =>
      jsonEncode([for (final f in t.fields) f.toJson()]);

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
