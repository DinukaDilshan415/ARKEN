import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:arken/core/crypto/crypto.dart';
import 'package:arken/core/router/app_routes.dart';
import 'package:arken/core/router/navigation.dart';
import 'package:arken/core/widgets/page_header.dart';
import 'package:arken/core/widgets/toasts.dart';
import 'package:arken/features/items/data/attachment_picker.dart';
import 'package:arken/features/items/domain/attachment.dart';
import 'package:arken/features/items/domain/item_repository.dart';
import 'package:arken/features/items/domain/item_template.dart';
import 'package:arken/features/items/domain/vault_item.dart';
import 'package:arken/features/items/presentation/controllers/attachments_controller.dart';
import 'package:arken/features/items/presentation/controllers/items_controller.dart';
import 'package:arken/features/items/presentation/widgets/attach_button.dart';
import 'package:arken/features/items/presentation/widgets/attachment_tile.dart';
import 'package:arken/features/items/presentation/widgets/template_field_input.dart';
import 'package:arken/features/items/presentation/widgets/vault_workspace.dart';
import 'package:arken/core/theme/arken_status_colors.dart';

/// Add (no [itemId]) or edit an item. The form is generated from the
/// selected template's fields.
class ItemFormScreen extends ConsumerStatefulWidget {
  const ItemFormScreen({
    super.key,
    this.itemId,
    this.initialTemplateId,
    this.inCategory,
  });

  final String? itemId;
  final String? initialTemplateId;

  /// Wide layout: the list shown next to the form.
  final String? inCategory;

  bool get isEditing => itemId != null;

  @override
  ConsumerState<ItemFormScreen> createState() => _ItemFormScreenState();
}

class _ItemFormScreenState extends ConsumerState<ItemFormScreen> {
  final _title = TextEditingController();
  final _notes = TextEditingController();
  final _fields = <String, TextEditingController>{};

  /// Files picked in this form; encrypted and attached on save.
  final _pending = <PickedAttachment>[];

  VaultItem? _original;
  String? _templateId;
  var _initialized = false;
  var _submitted = false;
  var _saving = false;

  @override
  void dispose() {
    for (final c in [_title, _notes, ..._fields.values]) {
      c.clear();
      c.dispose();
    }
    super.dispose();
  }

  TextEditingController _controllerFor(String key) =>
      _fields.putIfAbsent(key, TextEditingController.new);

  void _initialize(List<ItemTemplate> templates, List<VaultItem> items) {
    if (_initialized) return;
    _initialized = true;
    if (widget.isEditing) {
      final item = items.where((i) => i.id == widget.itemId).firstOrNull;
      if (item == null) return;
      _original = item;
      _templateId = item.templateId;
      _title.text = item.content.title;
      _notes.text = item.content.notes;
      for (final MapEntry(:key, :value) in item.content.fields.entries) {
        _controllerFor(key).text = value;
      }
    } else {
      final wanted = widget.initialTemplateId;
      _templateId = templates.any((t) => t.id == wanted)
          ? wanted
          : templates.first.id;
    }
  }

  ItemContent _content(ItemTemplate template) {
    final values = <String, String>{};
    for (final f in template.fields) {
      final raw = _controllerFor(f.key).text;
      // Secrets are stored exactly as typed; other values are trimmed.
      final v = f.sensitive || f.type.isObscured ? raw : raw.trim();
      if (v.trim().isNotEmpty) values[f.key] = v;
    }
    return ItemContent(
      title: _title.text.trim(),
      fields: values,
      notes: _notes.text.trim(),
      favorite: _original?.content.favorite ?? false,
      tags: _original?.content.tags ?? const [],
    );
  }

  bool _isValid(ItemTemplate template) =>
      _title.text.trim().isNotEmpty &&
      template.fields.every(
        (f) =>
            TemplateFieldInput.validate(f, _controllerFor(f.key).text) == null,
      );

  Future<void> _save(ItemTemplate template) async {
    setState(() => _submitted = true);
    if (!_isValid(template) || _saving) return;
    setState(() => _saving = true);
    final controller = ref.read(itemsControllerProvider.notifier);
    final attachments = ref.read(attachmentActionsProvider);
    try {
      final content = _content(template);
      final String itemId;
      if (_original case final original?) {
        itemId = (await controller.save(original, content)).id;
      } else {
        itemId = (await controller.create(template.id, content)).id;
      }
      if (_pending.isNotEmpty) {
        final failed = await attachments.attach(itemId, List.of(_pending));
        _pending.clear();
        if (failed.isNotEmpty && mounted) {
          showMessage(context, 'Could not attach: ${failed.join(', ')}');
        }
      }
      if (!mounted) return;
      if (isWideLayout(context)) {
        context.go(AppRoutes.itemDetail(itemId, inCategory: widget.inCategory));
      } else if (widget.isEditing) {
        goBack(context);
      } else {
        context.pushReplacement(AppRoutes.itemDetail(itemId));
      }
    } on StaleItemException {
      if (mounted) {
        showMessage(
          context,
          'This item was changed elsewhere. Reopen it and try again.',
        );
      }
    } on ItemValidationException catch (e) {
      if (mounted) showMessage(context, e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _cancel(ItemTemplate? template) async {
    final dirty =
        _pending.isNotEmpty ||
        template != null &&
            (_original == null
                ? _content(template).title.isNotEmpty ||
                      _content(template).fields.isNotEmpty ||
                      _notes.text.trim().isNotEmpty
                : !_sameContent(_content(template), _original!.content));
    if (dirty) {
      final discard = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Discard changes?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Keep editing'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Discard'),
            ),
          ],
        ),
      );
      if (discard != true) return;
    }
    if (!mounted) return;
    if (!isWideLayout(context)) {
      goBack(context);
    } else if (_original case final original?) {
      context.go(
        AppRoutes.itemDetail(original.id, inCategory: widget.inCategory),
      );
    } else {
      VaultNav.leaveItem(
        context,
        templateId: _templateId ?? 'login',
        inCategory: widget.inCategory,
      );
    }
  }

  Future<void> _pickAttachments() async {
    final picked = await ref.read(attachmentActionsProvider).pick();
    if (!mounted || picked.isEmpty) return;
    final tooBig = picked.where((f) => f.size > maxAttachmentBytes).toList();
    if (tooBig.isNotEmpty) {
      showMessage(
        context,
        'Too large (max ${formatBytes(maxAttachmentBytes)}): '
        '${tooBig.map((f) => f.name).join(', ')}',
      );
    }
    setState(
      () => _pending.addAll(picked.where((f) => f.size <= maxAttachmentBytes)),
    );
  }

  static bool _sameContent(ItemContent a, ItemContent b) {
    if (a.title != b.title || a.notes != b.notes) return false;
    if (a.fields.length != b.fields.length) return false;
    return a.fields.entries.every((e) => b.fields[e.key] == e.value);
  }

  @override
  Widget build(BuildContext context) {
    final templates = ref.watch(templatesProvider).value;
    final items = ref.watch(itemsControllerProvider).value;
    if (templates == null || items == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    _initialize(templates, items);
    final template = templates.where((t) => t.id == _templateId).firstOrNull;
    if (template == null) {
      return const Scaffold(
        body: Center(child: Text('This item no longer exists.')),
      );
    }

    final form = PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _cancel(template);
      },
      child: Scaffold(
        body: PageBody(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Header(
                title: widget.isEditing ? 'Edit item' : 'New item',
                saving: _saving,
                onCancel: () => _cancel(template),
                onSave: () => _save(template),
              ),
              if (!widget.isEditing)
                _TemplateChips(
                  templates: templates,
                  selectedId: template.id,
                  onSelected: (id) => setState(() => _templateId = id),
                ),
              Expanded(child: _form(template)),
            ],
          ),
        ),
      ),
    );
    if (!isWideLayout(context)) return form;

    // Wide: the form is the detail pane; the list stays on the category the
    // user started from (it doesn't jump when switching template chips).
    final original = _original;
    final category = listCategoryFor(
      widget.inCategory,
      original?.templateId ?? widget.initialTemplateId ?? template.id,
    );
    return VaultWorkspace(
      category: category,
      selectedItemId: original?.id,
      detail: form,
    );
  }

  Widget _form(ItemTemplate template) {
    final generator = ref.read(passwordGeneratorProvider);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      children: [
        const FormFieldLabel('Title *'),
        TextField(
          controller: _title,
          textCapitalization: TextCapitalization.sentences,
          style: Theme.of(context).textTheme.titleMedium,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            errorText: _submitted && _title.text.trim().isEmpty
                ? 'Title is required'
                : null,
          ),
        ),
        const SizedBox(height: 18),
        for (final field in template.fields)
          TemplateFieldInput(
            // Template id in the key so switching templates resets state.
            key: ValueKey('${template.id}/${field.key}'),
            field: field,
            controller: _controllerFor(field.key),
            errorText: _submitted
                ? TemplateFieldInput.validate(
                    field,
                    _controllerFor(field.key).text,
                  )
                : null,
            onGenerate: field.type.isGeneratable ? generator.generate : null,
          ),
        const FormFieldLabel('Notes'),
        TextField(
          controller: _notes,
          minLines: 2,
          maxLines: 8,
          textCapitalization: TextCapitalization.sentences,
          style: Theme.of(context).textTheme.titleMedium,
          decoration: const InputDecoration(
            hintText: 'Anything else to remember',
          ),
        ),
        const SizedBox(height: 20),
        AttachButton(onPressed: _pickAttachments),
        for (final (i, f) in _pending.indexed)
          AttachmentTile(
            name: f.name,
            size: f.size,
            mimeType: mimeTypeForName(f.name),
            trailing: IconButton(
              tooltip: 'Remove ${f.name}',
              icon: const Icon(Icons.close_rounded),
              onPressed: () => setState(() => _pending.removeAt(i)),
            ),
          ),
        if (_pending.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'Encrypted and attached when you save.',
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: context.colors.onSurfaceVariant),
            ),
          ),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.title,
    required this.saving,
    required this.onCancel,
    required this.onSave,
  });

  final String title;
  final bool saving;
  final VoidCallback onCancel;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 16, 20, 8),
      child: Row(
        children: [
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: context.colors.onSurfaceVariant,
              padding: const EdgeInsets.symmetric(horizontal: 8),
            ),
            onPressed: onCancel,
            child: const Text('Cancel'),
          ),
          Expanded(
            child: Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size(88, 48),
              padding: const EdgeInsets.symmetric(horizontal: 20),
            ),
            onPressed: saving ? null : onSave,
            child: saving
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  )
                : const Text('Save'),
          ),
        ],
      ),
    );
  }
}

class _TemplateChips extends StatelessWidget {
  const _TemplateChips({
    required this.templates,
    required this.selectedId,
    required this.onSelected,
  });

  final List<ItemTemplate> templates;
  final String selectedId;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
      child: Row(
        children: [
          for (final t in templates)
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: ChoiceChip(
                label: Text(t.name),
                selected: t.id == selectedId,
                showCheckmark: false,
                onSelected: (_) => onSelected(t.id),
              ),
            ),
        ],
      ),
    );
  }
}
