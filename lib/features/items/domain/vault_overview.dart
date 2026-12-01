import 'package:meta/meta.dart';

import 'package:arken/features/auth/domain/password_strength.dart';

import 'item_category.dart';
import 'item_template.dart';
import 'vault_item.dart';

/// An item field whose expiry date is near or past.
@immutable
class ExpiringField {
  const ExpiringField({
    required this.item,
    required this.field,
    required this.date,
    required this.daysLeft,
  });

  final VaultItem item;
  final TemplateField field;
  final DateTime date;

  /// Negative once expired; 0 = expires today.
  final int daysLeft;
}

/// Dashboard numbers, computed in memory from decrypted items.
@immutable
class VaultOverview {
  const VaultOverview({
    required this.totalItems,
    required this.categoryCounts,
    required this.healthScore,
    required this.weakItemIds,
    required this.reusedItemIds,
    required this.expiring,
  });

  /// How far ahead "expiring soon" looks.
  static const expiryWindowDays = 30;

  factory VaultOverview.compute(
    List<VaultItem> items,
    Map<String, ItemTemplate> templates, {
    required DateTime now,
  }) {
    final live = items.where((i) => !i.isDeleted).toList();

    final catalog = CategoryCatalog(templates: templates.values);
    final counts = {for (final c in catalog.all) c.id: 0};
    for (final item in live) {
      final category = catalog.forTemplate(item.templateId);
      if (category != null) counts[category.id] = counts[category.id]! + 1;
    }

    // Password health.
    final passwords = <(String itemId, String value)>[];
    for (final item in live) {
      for (final value in passwordValues(item, templates[item.templateId])) {
        passwords.add((item.id, value));
      }
    }
    final useCount = <String, int>{};
    for (final (_, value) in passwords) {
      useCount[value] = (useCount[value] ?? 0) + 1;
    }
    final weak = <String>{};
    final reused = <String>{};
    var total = 0;
    for (final (id, value) in passwords) {
      final strength = estimatePasswordStrength(value);
      var score = switch (strength) {
        PasswordStrength.strong || PasswordStrength.veryStrong => 100,
        PasswordStrength.fair => 60,
        PasswordStrength.weak || PasswordStrength.none => 20,
      };
      if (strength == PasswordStrength.weak) weak.add(id);
      if (useCount[value]! > 1) {
        reused.add(id);
        score = (score - 30).clamp(0, 100);
      }
      total += score;
    }
    final health = passwords.isEmpty ? 100 : (total / passwords.length).round();

    // Expiries.
    final today = DateTime(now.year, now.month, now.day);
    final expiring = <ExpiringField>[];
    for (final item in live) {
      final template = templates[item.templateId];
      if (template == null) continue;
      for (final field in template.fields.where((f) => f.expiry)) {
        final date = parseFieldDate(field.type, item.content.fields[field.key]);
        if (date == null) continue;
        final days = date.difference(today).inDays;
        if (days <= expiryWindowDays) {
          expiring.add(
            ExpiringField(item: item, field: field, date: date, daysLeft: days),
          );
        }
      }
    }
    expiring.sort((a, b) => a.daysLeft.compareTo(b.daysLeft));

    return VaultOverview(
      totalItems: live.length,
      categoryCounts: counts,
      healthScore: health,
      weakItemIds: weak,
      reusedItemIds: reused,
      expiring: expiring,
    );
  }

  final int totalItems;

  /// Live items per category id (built-in and custom, hidden or not).
  final Map<String, int> categoryCounts;

  /// 0–100. Strong passwords score 100, fair 60, weak 20; reuse costs 30.
  /// 100 when there are no passwords.
  final int healthScore;

  /// Items with at least one weak password.
  final Set<String> weakItemIds;

  /// Items sharing a password with another item.
  final Set<String> reusedItemIds;

  /// Expired or expiring within [expiryWindowDays], soonest first.
  final List<ExpiringField> expiring;
}

/// Non-empty values of password-type fields.
Iterable<String> passwordValues(VaultItem item, ItemTemplate? template) sync* {
  if (template == null) return;
  for (final f in template.fields) {
    if (f.type != FieldType.password) continue;
    final v = item.content.fields[f.key];
    if (v != null && v.isNotEmpty) yield v;
  }
}

/// Whether [item] has a weak password.
bool hasWeakPassword(VaultItem item, ItemTemplate? template) => passwordValues(
  item,
  template,
).any((v) => estimatePasswordStrength(v) == PasswordStrength.weak);

/// Parses stored date values: `yyyy-MM-dd` for [FieldType.date], `MM/YY`
/// for [FieldType.monthYear] (the last day of that month). Null if invalid.
DateTime? parseFieldDate(FieldType type, String? value) {
  if (value == null || value.trim().isEmpty) return null;
  final v = value.trim();
  if (type == FieldType.monthYear) {
    final m = RegExp(r'^(0[1-9]|1[0-2])/(\d{2})$').firstMatch(v);
    if (m == null) return null;
    final month = int.parse(m.group(1)!);
    final year = 2000 + int.parse(m.group(2)!);
    return DateTime(year, month + 1, 0); // day 0 = last day of month
  }
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(v);
  if (m == null) return null;
  final y = int.parse(m.group(1)!);
  final mo = int.parse(m.group(2)!);
  final d = int.parse(m.group(3)!);
  final date = DateTime(y, mo, d);
  // Reject overflow like 2026-02-31.
  if (date.year != y || date.month != mo || date.day != d) return null;
  return date;
}
