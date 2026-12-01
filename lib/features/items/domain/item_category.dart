import 'package:meta/meta.dart';

import 'item_template.dart';

/// A dashboard grouping of one or more templates (e.g. Finance = Card +
/// Bank). Categories are presentation groupings, not stored per item: an
/// item's category follows from its template.
///
/// Custom categories are user-made templates: the category's id is the
/// template's id and it contains only that template.
@immutable
class ItemCategory {
  const ItemCategory({
    required this.id,
    required this.name,
    required this.icon,
    required this.templateIds,
    this.isCustom = false,
  });

  /// The category of a custom (user-made) template.
  ItemCategory.custom(ItemTemplate template)
    : id = template.id,
      name = template.name,
      icon = template.icon,
      templateIds = [template.id],
      isCustom = true;

  final String id;
  final String name;

  /// Made by the user (editable, deletable when empty).
  final bool isCustom;

  /// Icon name, resolved to an `IconData` by the UI.
  final String icon;

  /// Templates in this category; the first is the default for "add".
  final List<String> templateIds;

  /// Empty for the "All items" pseudo-category.
  String get defaultTemplateId =>
      templateIds.isEmpty ? 'login' : templateIds.first;

  /// "All items" (no template list) contains everything.
  bool contains(String templateId) =>
      templateIds.isEmpty || templateIds.contains(templateId);

  bool get isAllItems => templateIds.isEmpty;
}

abstract final class ItemCategories {
  static const passwords = ItemCategory(
    id: 'passwords',
    name: 'Passwords',
    icon: 'lock',
    templateIds: ['login'],
  );
  static const finance = ItemCategory(
    id: 'finance',
    name: 'Finance',
    icon: 'credit_card',
    templateIds: ['card', 'bank'],
  );
  static const identity = ItemCategory(
    id: 'identity',
    name: 'Identity',
    icon: 'badge',
    templateIds: ['identity'],
  );
  static const documents = ItemCategory(
    id: 'documents',
    name: 'Documents',
    icon: 'description',
    templateIds: ['document'],
  );
  static const education = ItemCategory(
    id: 'education',
    name: 'Education',
    icon: 'school',
    templateIds: ['certificate'],
  );
  static const vehicles = ItemCategory(
    id: 'vehicles',
    name: 'Vehicles',
    icon: 'directions_car',
    templateIds: ['vehicle'],
  );
  static const medical = ItemCategory(
    id: 'medical',
    name: 'Medical',
    icon: 'medical',
    templateIds: ['medical'],
  );
  static const notes = ItemCategory(
    id: 'notes',
    name: 'Notes',
    icon: 'sticky_note',
    templateIds: ['note'],
  );
  static const keysWifi = ItemCategory(
    id: 'keys',
    name: 'Keys & Wi-Fi',
    icon: 'key',
    templateIds: ['wifi'],
  );

  /// Dashboard order.
  static const all = [
    passwords,
    finance,
    identity,
    documents,
    education,
    vehicles,
    medical,
    notes,
    keysWifi,
  ];

  /// Pseudo-category listing every item (desktop sidebar). Not part of
  /// [all], so it never shows up in the dashboard grid or counts.
  static const everything = ItemCategory(
    id: 'all',
    name: 'All items',
    icon: 'apps',
    templateIds: [],
  );

  static ItemCategory? byId(String id) {
    if (id == everything.id) return everything;
    for (final c in all) {
      if (c.id == id) return c;
    }
    return null;
  }

  /// The category a template belongs to (null for unmapped custom ones).
  static ItemCategory? forTemplate(String templateId) {
    for (final c in all) {
      if (c.contains(templateId)) return c;
    }
    return null;
  }
}

/// Every category of a vault: the built-ins followed by the user's own
/// (custom templates, in creation order), with the hidden ones marked.
@immutable
class CategoryCatalog {
  CategoryCatalog({
    Iterable<ItemTemplate> templates = const [],
    Set<String> hidden = const {},
  }) : all = [
         ...ItemCategories.all,
         for (final t in templates)
           if (!t.isBuiltIn) ItemCategory.custom(t),
       ],
       hidden = Set.unmodifiable(hidden);

  /// Built-ins first, then custom categories. Includes hidden ones.
  final List<ItemCategory> all;

  /// Ids of categories the user chose not to show.
  final Set<String> hidden;

  /// Shown on the dashboard and in the sidebar.
  List<ItemCategory> get visible => [
    for (final c in all)
      if (!hidden.contains(c.id)) c,
  ];

  List<ItemCategory> get custom => [
    for (final c in all)
      if (c.isCustom) c,
  ];

  bool isHidden(String id) => hidden.contains(id);

  ItemCategory? byId(String id) {
    if (id == ItemCategories.everything.id) return ItemCategories.everything;
    for (final c in all) {
      if (c.id == id) return c;
    }
    return null;
  }

  /// The category a template belongs to (hidden or not).
  ItemCategory? forTemplate(String templateId) {
    for (final c in all) {
      if (c.contains(templateId)) return c;
    }
    return null;
  }

  /// Case-insensitive name clash with another category ([exceptId] is the
  /// category being renamed).
  bool nameTaken(String name, {String? exceptId}) {
    final wanted = name.trim().toLowerCase();
    return [
      ItemCategories.everything,
      ...all,
    ].any((c) => c.id != exceptId && c.name.toLowerCase() == wanted);
  }
}

/// The category id an item of [templateId] lists under: its built-in
/// category, else the template's own id (custom categories share it).
String categoryIdForTemplate(String templateId) =>
    ItemCategories.forTemplate(templateId)?.id ?? templateId;
