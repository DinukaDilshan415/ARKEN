import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:arken/features/items/data/item_providers.dart';
import 'package:arken/features/items/domain/custom_category.dart';
import 'package:arken/features/items/domain/item_template.dart';
import 'package:arken/features/items/presentation/controllers/items_controller.dart';
import 'package:arken/features/settings/presentation/controllers/settings_controller.dart';

final categoriesControllerProvider = Provider<CategoriesController>(
  CategoriesController.new,
);

/// Creates, edits, deletes, shows and hides categories. Custom categories
/// are custom templates in the (encrypted) vault database, so they are in
/// every backup.
class CategoriesController {
  CategoriesController(this._ref);

  final Ref _ref;

  /// Adds a category with its own fields. Returns its template.
  Future<ItemTemplate> create({
    required String name,
    required String icon,
    required List<TemplateField> fields,
  }) async {
    final catalog = _ref.read(categoryCatalogProvider);
    final template = CustomCategoryRules.build(
      id: '${CustomCategoryRules.idPrefix}${_ref.read(itemIdGeneratorProvider)()}',
      name: name,
      icon: icon,
      fields: fields,
      nameTaken: catalog.nameTaken(name),
    );
    final created = await _ref
        .read(templateRepositoryProvider)
        .create(template);
    await _reload();
    return created;
  }

  /// Renames a custom category, changes its icon or fields. Existing
  /// fields keep their keys, so item values are untouched.
  Future<ItemTemplate> update(ItemTemplate template) async {
    final repo = _ref.read(templateRepositoryProvider);
    final current = await repo.getById(template.id);
    if (current == null || current.isBuiltIn) {
      throw StateError('Not a custom category: ${template.id}');
    }
    // Fields can be added and renamed, never removed: items may hold values.
    final keys = {for (final f in template.fields) f.key};
    if (!current.fields.every((f) => keys.contains(f.key))) {
      throw ArgumentError('Existing fields cannot be removed');
    }
    final checked = CustomCategoryRules.build(
      id: template.id,
      name: template.name,
      icon: template.icon,
      fields: template.fields,
      nameTaken: _ref
          .read(categoryCatalogProvider)
          .nameTaken(template.name, exceptId: template.id),
    );
    final updated = await repo.update(checked);
    await _reload();
    return updated;
  }

  /// Items using a custom category, including trashed ones.
  Future<int> itemCount(String categoryId) =>
      _ref.read(templateRepositoryProvider).itemCount(categoryId);

  /// Deletes an empty custom category. Throws `TemplateInUseException`
  /// while any item (even in the trash) uses it.
  Future<void> delete(String categoryId) async {
    await _ref.read(templateRepositoryProvider).delete(categoryId);
    final settings = _ref.read(settingsControllerProvider);
    if (settings.hiddenCategories.contains(categoryId)) {
      await setHidden(categoryId, hidden: false);
    }
    await _reload();
  }

  Future<void> setHidden(String categoryId, {required bool hidden}) => _ref
      .read(settingsControllerProvider.notifier)
      .setCategoryHidden(categoryId, hidden: hidden);

  Future<void> _reload() async {
    _ref.invalidate(templatesProvider);
    await _ref.read(templatesProvider.future);
  }
}
