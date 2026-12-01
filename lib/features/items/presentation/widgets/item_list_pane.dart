import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:arken/core/router/app_routes.dart';
import 'package:arken/core/router/navigation.dart';
import 'package:arken/core/widgets/hero_segmented.dart';
import 'package:arken/core/widgets/page_header.dart';
import 'package:arken/core/widgets/search_field.dart';
import 'package:arken/core/widgets/square_icon_button.dart';
import 'package:arken/features/items/domain/item_category.dart';
import 'package:arken/features/items/domain/item_search.dart';
import 'package:arken/features/items/domain/item_template.dart';
import 'package:arken/features/items/domain/vault_item.dart';
import 'package:arken/features/items/domain/vault_overview.dart';
import 'package:arken/features/items/presentation/controllers/items_controller.dart';

import 'item_tile.dart';

import 'package:arken/core/theme/arken_status_colors.dart';

enum ListFilter { all, favourites, weak, recent }

enum ListSort { recent, alphabetical }

typedef ListViewState = ({String query, ListFilter filter, ListSort sort});

/// Search / filter / sort per category. Kept outside the widget so it
/// survives route changes: on wide screens selecting an item swaps the page,
/// and the list pane must keep what the user typed.
final listViewStateProvider =
    NotifierProvider.family<ListViewStateNotifier, ListViewState, String>(
      ListViewStateNotifier.new,
    );

class ListViewStateNotifier extends Notifier<ListViewState> {
  ListViewStateNotifier(this.categoryId);
  final String categoryId;

  @override
  ListViewState build() =>
      (query: '', filter: ListFilter.all, sort: ListSort.recent);

  void setQuery(String q) =>
      state = (query: q, filter: state.filter, sort: state.sort);
  void setFilter(ListFilter f) =>
      state = (query: state.query, filter: f, sort: state.sort);
  void toggleSort() => state = (
    query: state.query,
    filter: state.filter,
    sort: state.sort == ListSort.recent
        ? ListSort.alphabetical
        : ListSort.recent,
  );
}

/// The items of one category with search, filter chips and sorting.
///
/// Full screen on phones ([embedded] false: back button, room for a FAB);
/// the middle pane on wide screens ([embedded] true: add button in the
/// header, [selectedItemId] highlighted).
class ItemListPane extends ConsumerStatefulWidget {
  const ItemListPane({
    super.key,
    required this.category,
    this.selectedItemId,
    this.embedded = false,
  });

  final ItemCategory category;
  final String? selectedItemId;
  final bool embedded;

  @override
  ConsumerState<ItemListPane> createState() => _ItemListPaneState();
}

class _ItemListPaneState extends ConsumerState<ItemListPane> {
  late final _search = TextEditingController(
    text: ref.read(listViewStateProvider(widget.category.id)).query,
  );

  /// "Recent" = edited within this many days.
  static const _recentDays = 30;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final items = ref.watch(itemsControllerProvider).value;
    final templates = ref.watch(templateMapProvider).value;
    if (items == null || templates == null) {
      return const Center(child: CircularProgressIndicator());
    }
    return _list(context, items, templates);
  }

  Widget _list(
    BuildContext context,
    List<VaultItem> allItems,
    Map<String, ItemTemplate> templates,
  ) {
    final theme = Theme.of(context);
    final category = widget.category;
    final view = ref.watch(listViewStateProvider(category.id));
    final notifier = ref.read(listViewStateProvider(category.id).notifier);
    final now = ref.watch(clockProvider)();

    final inCategory = allItems
        .where((i) => category.contains(i.templateId))
        .toList();
    final weakIds = {
      for (final i in inCategory)
        if (hasWeakPassword(i, templates[i.templateId])) i.id,
    };
    final templateIds = category.isAllItems
        ? templates.keys
        : category.templateIds;
    final hasPasswords = templateIds.any(
      (id) =>
          templates[id]?.fields.any((f) => f.type == FieldType.password) ??
          false,
    );

    var shown = searchItems(inCategory, view.query, templates: templates);
    shown = switch (view.filter) {
      ListFilter.all => shown,
      ListFilter.favourites => shown.where((i) => i.content.favorite).toList(),
      ListFilter.weak => shown.where((i) => weakIds.contains(i.id)).toList(),
      ListFilter.recent =>
        shown
            .where((i) => now.difference(i.updatedAt).inDays < _recentDays)
            .toList(),
    };
    if (view.query.trim().isEmpty && view.sort == ListSort.alphabetical) {
      shown.sort(
        (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
      );
    }

    final count = inCategory.length;
    final pad = widget.embedded ? 16.0 : 20.0;

    final empty = Padding(
      padding: const EdgeInsets.only(top: 48),
      child: Center(
        child: Text(
          inCategory.isEmpty
              ? 'No ${category.name.toLowerCase()} yet'
              : 'Nothing matches',
          style: theme.textTheme.bodyLarge?.copyWith(
            color: context.colors.onSurfaceVariant,
          ),
        ),
      ),
    );

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(pad, 16, pad, 16),
          sliver: SliverList.list(
            children: [
              Row(
                children: [
                  if (!widget.embedded) ...[
                    const BackSquareButton(),
                    const SizedBox(width: 14),
                  ],
                  Expanded(
                    child: Text(
                      category.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style:
                          (widget.embedded
                                  ? theme.textTheme.headlineSmall
                                  : theme.textTheme.headlineMedium)
                              ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                  if (category.isCustom) ...[
                    SquareIconButton(
                      icon: Icons.edit_outlined,
                      size: 40,
                      background: Colors.transparent,
                      tooltip: 'Edit category',
                      onPressed: () =>
                          context.push(AppRoutes.editCategory(category.id)),
                    ),
                    const SizedBox(width: 2),
                  ],
                  SquareIconButton(
                    icon: Icons.swap_vert_rounded,
                    size: 40,
                    background: Colors.transparent,
                    tooltip: view.sort == ListSort.recent
                        ? 'Sorted by recent · tap for A–Z'
                        : 'Sorted A–Z · tap for recent',
                    onPressed: notifier.toggleSort,
                  ),
                  const SizedBox(width: 6),
                  _CountBadge(count: count),
                  if (widget.embedded) ...[
                    const SizedBox(width: 8),
                    SquareIconButton(
                      icon: Icons.add_rounded,
                      size: 40,
                      background: context.colors.primary,
                      color: context.colors.onPrimary,
                      tooltip: 'Add to ${category.name}',
                      onPressed: () => VaultNav.add(
                        context,
                        templateId: category.defaultTemplateId,
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 18),
              SearchField(
                hint: 'Search ${category.name.toLowerCase()}',
                controller: _search,
                onChanged: notifier.setQuery,
              ),
              const SizedBox(height: 14),
              HeroSegmented<ListFilter>(
                selected: view.filter,
                onSelected: notifier.setFilter,
                segments: [
                  (ListFilter.all, 'All'),
                  (ListFilter.favourites, 'Favourites'),
                  if (hasPasswords)
                    (ListFilter.weak, 'Weak · ${weakIds.length}'),
                  (ListFilter.recent, 'Recent'),
                ],
              ),
            ],
          ),
        ),
        if (shown.isEmpty)
          SliverToBoxAdapter(child: empty)
        else
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              pad,
              0,
              pad,
              widget.embedded ? 16 : 120,
            ),
            sliver: ItemListCard(
              itemCount: shown.length,
              itemBuilder: (context, i) {
                final item = shown[i];
                return ItemTile(
                  item: item,
                  template: templates[item.templateId],
                  weak: weakIds.contains(item.id),
                  selected: item.id == widget.selectedItemId,
                  onTap: () => VaultNav.item(
                    context,
                    item.id,
                    inCategory: widget.embedded ? category.id : null,
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}

/// Tinted pill with the item count ("24").
class _CountBadge extends StatelessWidget {
  const _CountBadge({required this.count});
  final int count;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      container: true,
      label: '$count ${count == 1 ? 'item' : 'items'}',
      excludeSemantics: true,
      child: Container(
        constraints: const BoxConstraints(minWidth: 48),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: ShapeDecoration(
          color: Color.alphaBlend(
            c.secondary.withValues(alpha: 0.13),
            c.surface,
          ),
          shape: const StadiumBorder(),
        ),
        child: Text(
          '$count',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(color: c.secondary, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}
