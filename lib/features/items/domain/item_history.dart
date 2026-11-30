import 'package:meta/meta.dart';

import 'item_template.dart';
import 'vault_item.dart';

/// A previous version of an item, decrypted in memory.
@immutable
class ItemVersion {
  const ItemVersion({
    required this.id,
    required this.itemId,
    required this.versionNumber,
    required this.content,
    required this.changedFields,
    required this.createdAt,
    this.attachmentIds = const {},
  });

  final String id;
  final String itemId;

  /// 1, 2, 3… per item; higher is newer.
  final int versionNumber;

  /// The full item as it was before the change.
  final ItemContent content;

  /// Labels of what the change replaced ("Password", "Attachments").
  final List<String> changedFields;

  /// When this version was replaced (the time of the edit).
  final DateTime createdAt;

  /// Attachments this version had.
  final Set<String> attachmentIds;
}

/// Rules for item version history.
abstract final class ItemHistory {
  /// Versions kept per item; older ones are deleted on the next change.
  static const maxVersions = 3;

  static const titleLabel = 'Title';
  static const notesLabel = 'Notes';
  static const tagsLabel = 'Tags';
  static const attachmentsLabel = 'Attachments';

  /// Whether [a] and [b] hold the same data. The favourite flag is not
  /// versioned (starring an item is not an edit).
  static bool sameContent(ItemContent a, ItemContent b) =>
      changedKeys(a, b).isEmpty;

  /// Keys that differ: `title`, `notes`, `tags`, or a field key.
  static Set<String> changedKeys(ItemContent a, ItemContent b) => {
    if (a.title != b.title) 'title',
    if (a.notes != b.notes) 'notes',
    if (!_sameList(a.tags, b.tags)) 'tags',
    for (final key in {...a.fields.keys, ...b.fields.keys})
      if ((a.fields[key] ?? '') != (b.fields[key] ?? '')) key,
  };

  /// User-facing labels of what changed from [before] to [after], in
  /// template order ("Title", "Password", "Notes", "Attachments").
  static List<String> changedFields(
    ItemContent before,
    ItemContent after, {
    ItemTemplate? template,
    bool attachmentsChanged = false,
  }) {
    final keys = changedKeys(before, after);
    final templateKeys = [
      for (final f in template?.fields ?? const <TemplateField>[]) f.key,
    ];
    String labelFor(String key) =>
        template?.fields.where((f) => f.key == key).firstOrNull?.label ?? key;
    return [
      if (keys.contains('title')) titleLabel,
      for (final key in templateKeys)
        if (keys.contains(key)) labelFor(key),
      // Fields the template no longer defines.
      for (final key in keys)
        if (!{'title', 'notes', 'tags', ...templateKeys}.contains(key)) key,
      if (keys.contains('notes')) notesLabel,
      if (keys.contains('tags')) tagsLabel,
      if (attachmentsChanged) attachmentsLabel,
    ];
  }

  static bool _sameList(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
