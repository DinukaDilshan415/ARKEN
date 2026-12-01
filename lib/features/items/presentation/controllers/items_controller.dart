import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:arken/features/items/data/item_providers.dart';
import 'package:arken/features/items/domain/attachment.dart';
import 'package:arken/features/items/domain/item_category.dart';
import 'package:arken/features/items/domain/item_history.dart';
import 'package:arken/features/items/domain/item_repository.dart';
import 'package:arken/features/items/domain/item_template.dart';
import 'package:arken/features/items/domain/vault_item.dart';
import 'package:arken/features/items/domain/vault_overview.dart';
import 'package:arken/features/settings/presentation/controllers/settings_controller.dart';

/// Clock for anything date-relative (greetings, expiry). Overridable in tests.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// All templates, in display order.
final templatesProvider = FutureProvider<List<ItemTemplate>>(
  (ref) => ref.watch(templateRepositoryProvider).getAll(),
);

/// Templates by id.
final templateMapProvider = FutureProvider<Map<String, ItemTemplate>>((
  ref,
) async {
  final templates = await ref.watch(templatesProvider.future);
  return {for (final t in templates) t.id: t};
});

/// Built-in and custom categories, with the user's hidden ones marked.
/// Built-ins only until the templates have loaded.
final categoryCatalogProvider = Provider<CategoryCatalog>((ref) {
  final templates = ref.watch(templatesProvider).value ?? const [];
  final hidden = ref.watch(
    settingsControllerProvider.select((s) => s.hiddenCategories),
  );
  return CategoryCatalog(templates: templates, hidden: hidden);
});

/// Dashboard numbers derived from the decrypted items.
final vaultOverviewProvider = FutureProvider<VaultOverview>((ref) async {
  final items = await ref.watch(itemsControllerProvider.future);
  final templates = await ref.watch(templateMapProvider.future);
  return VaultOverview.compute(
    items,
    templates,
    now: ref.watch(clockProvider)(),
  );
});

/// Previous versions of an item, newest first. Decrypted only while the
/// vault is unlocked (the repository is disposed on lock).
final itemHistoryProvider = FutureProvider.family<List<ItemVersion>, String>(
  (ref, itemId) => ref.watch(itemRepositoryProvider).history(itemId),
);

/// Decrypted metadata of an item's current attachments.
final itemAttachmentsProvider = FutureProvider.family<List<Attachment>, String>(
  (ref, itemId) => ref.watch(attachmentRepositoryProvider).listForItem(itemId),
);

/// Live (non-trashed) items, newest first, for the current unlock session.
final itemsControllerProvider =
    AsyncNotifierProvider<ItemsController, List<VaultItem>>(
      ItemsController.new,
    );

class ItemsController extends AsyncNotifier<List<VaultItem>> {
  @override
  Future<List<VaultItem>> build() => ref.watch(itemRepositoryProvider).getAll();

  ItemRepository get _repo => ref.read(itemRepositoryProvider);

  Future<VaultItem> create(String templateId, ItemContent content) async {
    final item = await _repo.create(templateId: templateId, content: content);
    await _reload();
    return item;
  }

  /// Saves an edit (and attachment changes) as one new version; the
  /// previous one goes into history.
  Future<VaultItem> save(
    VaultItem item,
    ItemContent content, {
    Iterable<String> addAttachmentIds = const [],
    Iterable<String> removeAttachmentIds = const [],
  }) async {
    final updated = await _repo.updateItem(
      item,
      content,
      addAttachmentIds: addAttachmentIds,
      removeAttachmentIds: removeAttachmentIds,
    );
    await _reload();
    _refreshItem(item.id);
    return updated;
  }

  /// Makes an older version current (the current one goes into history).
  Future<VaultItem> restoreVersion(VaultItem item, String versionId) async {
    final updated = await _repo.restoreVersion(item, versionId);
    await _reload();
    _refreshItem(item.id);
    return updated;
  }

  Future<void> deleteVersion(String itemId, String versionId) async {
    await _repo.deleteVersion(versionId);
    _refreshItem(itemId);
  }

  Future<void> clearHistory(String itemId) async {
    await _repo.clearHistory(itemId);
    _refreshItem(itemId);
  }

  void _refreshItem(String itemId) {
    ref
      ..invalidate(itemHistoryProvider(itemId))
      ..invalidate(itemAttachmentsProvider(itemId));
  }

  Future<VaultItem> toggleFavorite(VaultItem item) =>
      save(item, item.content.copyWith(favorite: !item.content.favorite));

  Future<void> moveToTrash(String id) async {
    await _repo.delete(id);
    await _reload();
  }

  Future<void> restore(String id) async {
    await _repo.restore(id);
    await _reload();
  }

  Future<void> _reload() async {
    state = AsyncData(await _repo.getAll());
  }
}
