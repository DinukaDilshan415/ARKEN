import 'package:material_ui/material_ui.dart';

import 'package:arken/core/router/navigation.dart';
import 'package:arken/core/widgets/page_header.dart';
import 'package:arken/features/items/domain/item_category.dart';
import 'package:arken/features/items/presentation/widgets/item_list_pane.dart';
import 'package:arken/features/items/presentation/widgets/vault_workspace.dart';

/// Items in one category. Phones: full screen with a FAB. Wide screens: the
/// three-pane workspace with an empty detail pane.
class CategoryListScreen extends StatelessWidget {
  const CategoryListScreen({super.key, required this.categoryId});

  final String categoryId;

  @override
  Widget build(BuildContext context) {
    final category = ItemCategories.byId(categoryId);
    if (category == null) {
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
