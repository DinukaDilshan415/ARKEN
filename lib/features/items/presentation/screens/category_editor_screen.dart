import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:arken/core/router/app_routes.dart';
import 'package:arken/core/theme/arken_status_colors.dart';
import 'package:arken/core/widgets/arken_icons.dart';
import 'package:arken/core/widgets/form_card.dart';
import 'package:arken/core/widgets/page_header.dart';
import 'package:arken/core/widgets/toasts.dart';
import 'package:arken/features/items/domain/custom_category.dart';
import 'package:arken/features/items/domain/item_repository.dart';
import 'package:arken/features/items/domain/item_template.dart';
import 'package:arken/features/items/presentation/controllers/categories_controller.dart';
import 'package:arken/features/items/presentation/controllers/items_controller.dart';
import 'package:arken/features/items/presentation/widgets/category_icon_picker.dart';
import 'package:arken/features/items/presentation/widgets/custom_field_editor.dart';

/// Creates a custom category ([categoryId] null) or edits one: name, icon
/// and fields. Saved fields can be renamed but not removed, so no item
/// ever loses a value. An empty category can be deleted.
class CategoryEditorScreen extends ConsumerStatefulWidget {
  const CategoryEditorScreen({super.key, this.categoryId});

  final String? categoryId;

  bool get isEditing => categoryId != null;

  @override
  ConsumerState<CategoryEditorScreen> createState() =>
      _CategoryEditorScreenState();
}

class _CategoryEditorScreenState extends ConsumerState<CategoryEditorScreen> {
  final _name = TextEditingController();
  var _icon = customCategoryIconDefault;
  final _fields = <FieldDraft>[];
  ItemTemplate? _original;
  var _initialized = false;
  var _busy = false;

  /// Errors appear after the first save attempt.
  var _showErrors = false;

  @override
  void dispose() {
    _name.dispose();
    for (final f in _fields) {
      f.dispose();
    }
    super.dispose();
  }

  void _initialize(List<ItemTemplate> templates) {
    if (_initialized) return;
    _initialized = true;
    final t = templates.where((t) => t.id == widget.categoryId).firstOrNull;
    if (t == null || t.isBuiltIn) return;
    _original = t;
    _name.text = t.name;
    _icon = t.icon;
    _fields.addAll(t.fields.map(FieldDraft.of));
  }

  List<String> get _labels => [for (final f in _fields) f.label.text];

  String? get _nameError => CustomCategoryRules.nameError(
    _name.text,
    taken: ref
        .read(categoryCatalogProvider)
        .nameTaken(_name.text, exceptId: widget.categoryId),
  );

  bool get _valid =>
      _nameError == null &&
      _fields.every(
        (f) => CustomCategoryRules.labelError(f.label.text, _labels) == null,
      );

  void _addField() {
    final key = CustomCategoryRules.nextFieldKey([
      ...?_original?.fields,
      for (final f in _fields) f.toField(),
    ]);
    setState(() => _fields.add(FieldDraft(key: key)));
  }

  void _removeField(FieldDraft draft) {
    setState(() => _fields.remove(draft));
    draft.dispose();
  }

  Future<void> _save() async {
    if (_busy) return;
    if (!_valid) {
      setState(() => _showErrors = true);
      return;
    }
    setState(() => _busy = true);
    final controller = ref.read(categoriesControllerProvider);
    final fields = [for (final f in _fields) f.toField()];
    try {
      final original = _original;
      if (original == null) {
        await controller.create(name: _name.text, icon: _icon, fields: fields);
      } else {
        await controller.update(
          ItemTemplate(
            id: original.id,
            name: _name.text,
            icon: _icon,
            fields: fields,
          ),
        );
      }
      if (!mounted) return;
      showSuccessToast(
        context,
        original == null ? 'Category created' : 'Category saved',
      );
      goBack(context);
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      showMessage(context, 'Could not save the category. Try again.');
    }
  }

  Future<void> _delete() async {
    final original = _original;
    if (original == null || _busy) return;
    final controller = ref.read(categoriesControllerProvider);
    final count = await controller.itemCount(original.id);
    if (!mounted) return;
    if (count > 0) {
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('This category isn’t empty'),
          content: Text(
            '$count ${count == 1 ? 'item uses' : 'items use'} '
            '“${original.name}” (the trash counts too). Delete '
            '${count == 1 ? 'it' : 'them'} for good first, or hide the '
            'category instead.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('OK'),
            ),
          ],
        ),
      );
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete “${original.name}”?'),
        content: const Text('The category is empty. This can’t be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(
              'Delete',
              style: TextStyle(color: context.colors.error),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await controller.delete(original.id);
      if (!mounted) return;
      showSuccessToast(context, 'Category deleted');
      _leaveDeleted(original.id);
    } on TemplateInUseException {
      if (!mounted) return;
      setState(() => _busy = false);
      showMessage(context, 'Items use this category; it was kept.');
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      showMessage(context, 'Could not delete the category. Try again.');
    }
  }

  /// Pops the editor, and the deleted category's list if it was under it.
  void _leaveDeleted(String categoryId) {
    final router = GoRouter.of(context);
    if (router.canPop()) router.pop();
    final now = router.routerDelegate.currentConfiguration.uri.path;
    if (now != AppRoutes.category(categoryId)) return;
    router.canPop() ? router.pop() : router.go(AppRoutes.dashboard);
  }

  @override
  Widget build(BuildContext context) {
    final templates = ref.watch(templatesProvider).value;
    if (templates == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    _initialize(templates);
    if (widget.isEditing && _original == null) {
      return const Scaffold(
        body: Center(child: Text('This category no longer exists.')),
      );
    }
    return Scaffold(
      bottomNavigationBar: SafeArea(
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: FilledButton(
                onPressed: _busy ? null : _save,
                child: _busy
                    ? const SizedBox.square(
                        dimension: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.5),
                      )
                    : Text(
                        widget.isEditing ? 'Save category' : 'Create category',
                      ),
              ),
            ),
          ),
        ),
      ),
      body: PageBody(child: _form(context)),
    );
  }

  Widget _form(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      children: [
        Row(
          children: [
            const BackSquareButton(),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                widget.isEditing ? 'Edit category' : 'New category',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 22),
        FormCard(
          children: [
            const FieldLabel('Name'),
            TextField(
              key: const ValueKey('category-name'),
              controller: _name,
              enabled: !_busy,
              autofocus: !widget.isEditing,
              textCapitalization: TextCapitalization.words,
              maxLength: CustomCategoryRules.maxNameLength,
              decoration: InputDecoration(
                hintText: 'e.g. Insurance, Gaming, Travel',
                counterText: '',
                errorText: _showErrors ? _nameError : null,
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 18),
            const FieldLabel('Icon'),
            CategoryIconPicker(
              selected: _icon,
              enabled: !_busy,
              onSelected: (name) => setState(() => _icon = name),
            ),
          ],
        ),
        const SizedBox(height: 24),
        Text(
          'Fields',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Every item already has a title and notes. Add the extra fields '
          'you want to fill in.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: context.colors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 14),
        for (final (i, draft) in _fields.indexed) ...[
          CustomFieldEditor(
            key: ObjectKey(draft),
            draft: draft,
            index: i,
            enabled: !_busy,
            errorText: _showErrors
                ? CustomCategoryRules.labelError(draft.label.text, _labels)
                : null,
            onChanged: () => setState(() {}),
            onRemove: draft.existing ? null : () => _removeField(draft),
          ),
          const SizedBox(height: 12),
        ],
        if (_fields.length < CustomCategoryRules.maxFields)
          OutlinedButton.icon(
            onPressed: _busy ? null : _addField,
            icon: const Icon(Icons.add_rounded),
            label: const Text('Add field'),
          ),
        if (widget.isEditing) ...[
          const SizedBox(height: 28),
          TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: context.colors.error),
            onPressed: _busy ? null : _delete,
            icon: const Icon(Icons.delete_outline_rounded),
            label: const Text('Delete category'),
          ),
        ],
      ],
    );
  }
}
