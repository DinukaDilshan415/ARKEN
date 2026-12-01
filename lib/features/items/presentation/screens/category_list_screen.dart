import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:arken/core/router/navigation.dart';
import 'package:arken/core/widgets/page_header.dart';
import 'package:arken/features/items/presentation/controllers/items_controller.dart';
import 'package:arken/features/items/presentation/widgets/item_list_pane.dart';
import 'package:arken/features/items/presentation/widgets/vault_workspace.dart';

/// Items in one category. Phones: full screen with a FAB. Wide screens: the
/// three-pane workspace with an empty detail pane.
class CategoryListScreen extends ConsumerWidget {
  const CategoryListScreen({super.key, required this.categoryId});

  final String categoryId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final category = ref.watch(categoryCatalogProvider).byId(categoryId);
    if (category == null) {
      // Custom categories appear once the templates have loaded.
      if (!ref.watch(templatesProvider).hasValue) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      return const Scaffold(body: Center(child: Text('Unknown category')));
    }
    if (isWideLayout(context)) {
      return VaultWorkspace(category: category, detail: const NoItemSelected());
    }
    return Scaffold(
      floatingActionButton: FloatingActionButton(
        tooltip: 'Add to ${category.name}',
        onPressed: () =>
            VaultNav.add(context, templateId: category.defaultTemplateId),
        child: const Icon(Icons.add_rounded, size: 32),
      ),
      body: PageBody(child: ItemListPane(category: category)),
    );
  }
}
