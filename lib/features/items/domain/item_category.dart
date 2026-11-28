import 'package:meta/meta.dart';

/// A dashboard grouping of one or more templates (e.g. Finance = Card +
/// Bank). Categories are presentation groupings, not stored per item: an
/// item's category follows from its template.
@immutable
class ItemCategory {
  const ItemCategory({
    required this.id,
    required this.name,
    required this.icon,
    required this.templateIds,
  });

  final String id;
  final String name;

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
