import 'package:material_ui/material_ui.dart';

import 'package:arken/core/theme/arken_status_colors.dart';
import 'package:arken/features/items/domain/custom_category.dart';
import 'package:arken/features/items/domain/item_template.dart';

/// One field of a category being designed. [existing] fields (already
/// saved, items may hold values) can be renamed but not removed, and their
/// type is fixed.
class FieldDraft {
  FieldDraft({
    required this.key,
    String label = '',
    this.type = FieldType.text,
    bool? sensitive,
    this.expiry = false,
    this.existing = false,
  }) : label = TextEditingController(text: label),
       sensitive = sensitive ?? type.isObscured;

  factory FieldDraft.of(TemplateField f) => FieldDraft(
    key: f.key,
    label: f.label,
    type: f.type,
    sensitive: f.sensitive,
    expiry: f.expiry,
    existing: true,
  );

  final String key;
  final TextEditingController label;
  FieldType type;
  bool sensitive;
  bool expiry;
  final bool existing;

  TemplateField toField() => CustomCategoryRules.field(
    key: key,
    label: label.text,
    type: type,
    sensitive: sensitive,
    expiry: expiry,
  );

  void dispose() => label.dispose();
}

/// Card editing one [FieldDraft]: name, type, "hide value" and, for dates,
/// "show in expiring soon".
class CustomFieldEditor extends StatelessWidget {
  const CustomFieldEditor({
    super.key,
    required this.draft,
    required this.index,
    required this.onChanged,
    this.errorText,
    this.onRemove,
    this.enabled = true,
  });

  final FieldDraft draft;
  final int index;
  final VoidCallback onChanged;
  final String? errorText;

  /// Null for saved fields (they can't be removed).
  final VoidCallback? onRemove;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final theme = Theme.of(context);
    final type = draft.type;
    // Material (not a decorated box) so the switches' ink shows.
    return Material(
      color: c.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(context.shapes.cardRadius),
        side: BorderSide(color: c.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 6, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextField(
                    key: ValueKey('field-label-$index'),
                    controller: draft.label,
                    enabled: enabled,
                    textCapitalization: TextCapitalization.sentences,
                    maxLength: CustomCategoryRules.maxLabelLength,
                    decoration: InputDecoration(
                      labelText: 'Field name',
                      hintText: 'e.g. Policy number',
                      errorText: errorText,
                      counterText: '',
                      filled: true,
                      fillColor: c.surfaceContainer,
                    ),
                    onChanged: (_) => onChanged(),
                  ),
                ),
                if (onRemove != null)
                  IconButton(
                    tooltip: 'Remove field',
                    onPressed: enabled ? onRemove : null,
                    icon: Icon(Icons.close_rounded, color: c.onSurfaceVariant),
                  ),
                if (onRemove == null) const SizedBox(width: 8),
              ],
            ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: DropdownButtonFormField<FieldType>(
                key: ValueKey('field-type-$index'),
                initialValue: type,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: 'Type',
                  helperText: draft.existing
                      ? 'Saved fields keep their type'
                      : null,
                  filled: true,
                  fillColor: c.surfaceContainer,
                ),
                items: [
                  for (final t in {
                    ...CustomCategoryRules.fieldTypes,
                    type, // a saved field may use another type
                  })
                    DropdownMenuItem(
                      value: t,
                      child: Text(CustomCategoryRules.label(t)),
                    ),
                ],
                onChanged: draft.existing || !enabled
                    ? null
                    : (t) {
                        if (t == null) return;
                        draft
                          ..type = t
                          ..sensitive = t.isObscured
                          ..expiry = false;
                        onChanged();
                      },
              ),
            ),
            if (!type.isObscured)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: const Text('Hide value'),
                subtitle: Text(
                  'Masked until revealed; never searched',
                  style: theme.textTheme.bodySmall,
                ),
                value: draft.sensitive,
                onChanged: enabled
                    ? (v) {
                        draft.sensitive = v;
                        onChanged();
                      }
                    : null,
              ),
            if (type == FieldType.date)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: const Text('Expiry date'),
                subtitle: Text(
                  'Warn me on the dashboard before it passes',
                  style: theme.textTheme.bodySmall,
                ),
                value: draft.expiry,
                onChanged: enabled
                    ? (v) {
                        draft.expiry = v;
                        onChanged();
                      }
                    : null,
              ),
          ],
        ),
      ),
    );
  }
}
