import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:arken/features/items/data/item_providers.dart';
import 'package:arken/features/items/domain/item_repository.dart';
import 'package:arken/features/items/domain/item_template.dart';
import 'package:arken/features/items/domain/vault_item.dart';
import 'package:arken/features/items/domain/vault_overview.dart';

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

  Future<VaultItem> save(VaultItem item, ItemContent content) async {
    final updated = await _repo.update(item, content);
    await _reload();
    return updated;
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
