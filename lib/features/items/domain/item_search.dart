import 'item_template.dart';
import 'vault_item.dart';

/// Filters and ranks decrypted items in memory. No search index is ever
/// written to disk.
///
/// * Case-insensitive; every whitespace-separated term must match somewhere.
/// * Searches title, tags, notes, the template name and **non-sensitive**
///   field values. Sensitive fields (passwords, PINs, card numbers…) are
///   never matched, so typing a secret can't reveal which item holds it.
/// * Ranking: title starts with the query > title contains every term >
///   other matches; favorites first within a rank; then most recently
///   updated.
List<VaultItem> searchItems(
  Iterable<VaultItem> items,
  String query, {
  required Map<String, ItemTemplate> templates,
  String? templateId,
}) {
  final q = query.trim().toLowerCase();
  final terms = q.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();

  final scored = <(VaultItem, int)>[];
  for (final item in items) {
    if (item.isDeleted) continue;
    if (templateId != null && item.templateId != templateId) continue;

    if (terms.isEmpty) {
      scored.add((item, 0));
      continue;
    }

    final title = item.title.toLowerCase();
    final haystack = _searchableText(item, templates[item.templateId]);
    if (!terms.every(haystack.contains)) continue;

    final rank = title.startsWith(q)
        ? 2
        : terms.every(title.contains)
        ? 1
        : 0;
    scored.add((item, rank));
  }

  scored.sort((a, b) {
    final byRank = b.$2.compareTo(a.$2);
    if (byRank != 0) return byRank;
    final byFav = (b.$1.content.favorite ? 1 : 0).compareTo(
      a.$1.content.favorite ? 1 : 0,
    );
    if (byFav != 0) return byFav;
    return b.$1.updatedAt.compareTo(a.$1.updatedAt);
  });
  return [for (final (item, _) in scored) item];
}

String _searchableText(VaultItem item, ItemTemplate? template) {
  final c = item.content;
  final parts = <String>[c.title, c.notes, ...c.tags];
  if (template != null) parts.add(template.name);
  for (final MapEntry(:key, :value) in c.fields.entries) {
    final field = template?.field(key);
    // Unknown fields (no template definition) are treated as sensitive.
    if (field == null || field.sensitive) continue;
    parts.add(value);
  }
  return parts.join('\n').toLowerCase();
}
