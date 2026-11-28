import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:arken/core/router/navigation.dart';
import 'package:arken/core/widgets/page_header.dart';
import 'package:arken/core/widgets/search_field.dart';
import 'package:arken/features/items/domain/item_search.dart';
import 'package:arken/features/items/domain/vault_overview.dart';
import 'package:arken/features/items/presentation/controllers/items_controller.dart';
import 'package:arken/features/items/presentation/widgets/item_tile.dart';
import 'package:arken/core/theme/arken_status_colors.dart';

/// Search tab: in-memory search across every live item.
class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final items = ref.watch(itemsControllerProvider).value ?? const [];
    final templates = ref.watch(templateMapProvider).value ?? const {};
    final results = searchItems(items, _query.text, templates: templates);

    return Scaffold(
      body: PageBody(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
              child: Text(
                'Search',
                style: theme.textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: SearchField(
                hint: 'Search your vault',
                controller: _query,
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
              child: Text(
                _query.text.trim().isEmpty
                    ? 'Recently edited'
                    : '${results.length} '
                          '${results.length == 1 ? 'result' : 'results'}',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: context.colors.onSurfaceVariant,
                ),
              ),
            ),
            Expanded(
              child: results.isEmpty
                  ? Center(
                      child: Text(
                        items.isEmpty ? 'Your vault is empty' : 'No matches',
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: context.colors.onSurfaceVariant,
                        ),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                      itemCount: results.length,
                      itemBuilder: (context, i) {
                        final item = results[i];
                        final template = templates[item.templateId];
                        return ItemTile(
                          item: item,
                          template: template,
                          weak: hasWeakPassword(item, template),
                          onTap: () => VaultNav.item(context, item.id),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
