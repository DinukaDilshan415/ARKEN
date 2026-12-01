import 'item_template.dart';

/// Rules for user-made categories (custom templates).
abstract final class CustomCategoryRules {
  static const maxNameLength = 30;
  static const maxFields = 20;
  static const maxLabelLength = 40;

  /// Prefix of custom template ids, so they never clash with built-ins.
  static const idPrefix = 'custom-';

  /// Field types offered when designing a category.
  static const fieldTypes = [
    FieldType.text,
    FieldType.multiline,
    FieldType.password,
    FieldType.pin,
    FieldType.number,
    FieldType.email,
    FieldType.url,
    FieldType.phone,
    FieldType.date,
  ];

  static String label(FieldType type) => switch (type) {
    FieldType.text => 'Text',
    FieldType.multiline => 'Long text',
    FieldType.password => 'Password',
    FieldType.pin => 'PIN / code',
    FieldType.number => 'Number',
    FieldType.email => 'Email',
    FieldType.url => 'Website',
    FieldType.phone => 'Phone',
    FieldType.date => 'Date',
    FieldType.cardNumber => 'Card number',
    FieldType.monthYear => 'Month / year',
    FieldType.totp => 'Two-factor secret',
  };

  /// Error for a category name, or null if it is fine.
  static String? nameError(String name, {required bool taken}) {
    final n = name.trim();
    if (n.isEmpty) return 'Give the category a name';
    if (n.length > maxNameLength) {
      return 'Use at most $maxNameLength characters';
    }
    if (taken) return 'You already have a category called “$n”';
    return null;
  }

  /// Error for one field label among [allLabels], or null.
  static String? labelError(String label, List<String> allLabels) {
    final l = label.trim();
    if (l.isEmpty) return 'Name this field';
    if (l.length > maxLabelLength) {
      return 'Use at most $maxLabelLength characters';
    }
    final same = allLabels
        .where((o) => o.trim().toLowerCase() == l.toLowerCase())
        .length;
    if (same > 1) return 'Two fields have this name';
    return null;
  }

  /// A key not used by [fields]: `f1`, `f2`… Keys never change once
  /// items use them, so a renamed field keeps its values.
  static String nextFieldKey(Iterable<TemplateField> fields) {
    var n = 0;
    for (final f in fields) {
      final m = RegExp(r'^f(\d+)$').firstMatch(f.key);
      if (m != null) {
        final v = int.parse(m.group(1)!);
        if (v > n) n = v;
      }
    }
    return 'f${n + 1}';
  }

  /// A field of [type]: passwords and PINs are hidden, dates may expire.
  static TemplateField field({
    required String key,
    required String label,
    required FieldType type,
    bool? sensitive,
    bool expiry = false,
  }) => TemplateField(
    key: key,
    label: label.trim(),
    type: type,
    sensitive: sensitive ?? type.isObscured,
    expiry: type == FieldType.date && expiry,
  );

  /// Validates and builds the template. Throws [ArgumentError] when the
  /// name, labels or field count break the rules.
  static ItemTemplate build({
    required String id,
    required String name,
    required String icon,
    required List<TemplateField> fields,
    bool nameTaken = false,
  }) {
    if (!id.startsWith(idPrefix)) {
      throw ArgumentError.value(id, 'id', 'must start with $idPrefix');
    }
    final nameIssue = nameError(name, taken: nameTaken);
    if (nameIssue != null) throw ArgumentError.value(name, 'name', nameIssue);
    if (fields.length > maxFields) {
      throw ArgumentError.value(fields.length, 'fields', 'too many');
    }
    final labels = [for (final f in fields) f.label];
    for (final l in labels) {
      final issue = labelError(l, labels);
      if (issue != null) throw ArgumentError.value(l, 'label', issue);
    }
    final keys = {for (final f in fields) f.key};
    if (keys.length != fields.length) {
      throw ArgumentError.value(keys, 'fields', 'duplicate keys');
    }
    return ItemTemplate(id: id, name: name.trim(), icon: icon, fields: fields);
  }
}
