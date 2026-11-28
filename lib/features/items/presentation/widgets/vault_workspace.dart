import 'package:material_ui/material_ui.dart';

import 'package:arken/core/router/navigation.dart';
import 'package:arken/core/widgets/app_sidebar.dart';
import 'package:arken/features/items/domain/item_category.dart';

import 'item_list_pane.dart';

import 'package:arken/core/theme/arken_status_colors.dart';

/// Wide-screen layout: sidebar | item list | detail.
class VaultWorkspace extends StatelessWidget {
  const VaultWorkspace({
    super.key,
    required this.category,
    required this.detail,
    this.selectedItemId,
  });

  final ItemCategory category;
  final String? selectedItemId;

  /// Item detail, the add/edit form, or [NoItemSelected].
  final Widget detail;

  /// List pane width: narrower when the window is narrow.
  static double listWidth(double windowWidth) =>
      windowWidth < compactSidebarBelow ? 320 : 380;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final minWidth =
        AppSidebar.compactWidth + listWidth(width) + 2 + 280; // + detail
    return Scaffold(
      // Decided at layout time: while a resize swaps this page for the phone
      // layout, a frame may lay it out narrow; show just the detail then.
      body: LayoutBuilder(
        builder: (context, constraints) => constraints.maxWidth < minWidth
            ? SafeArea(child: detail)
            : _panes(context, width),
      ),
    );
  }

  Widget _panes(BuildContext context, double width) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSidebar(selected: AppSidebar.categoryKey(category.id)),
        const VerticalDivider(width: 1),
        SizedBox(
          width: listWidth(width),
          child: SafeArea(
            left: false,
            right: false,
            child: ItemListPane(
              // Rebuild the pane (and its search field) per category.
              key: ValueKey('list-${category.id}'),
              category: category,
              selectedItemId: selectedItemId,
              embedded: true,
            ),
          ),
        ),
        const VerticalDivider(width: 1),
        Expanded(
          child: ColoredBox(
            color: context.colors.surfaceContainerLowest,
            child: SafeArea(left: false, child: detail),
          ),
        ),
      ],
    );
  }
}

/// Detail pane placeholder when nothing is open.
class NoItemSelected extends StatelessWidget {
  const NoItemSelected({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: context.colors.surfaceContainer,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: context.colors.outlineVariant),
            ),
            child: Icon(
              Icons.touch_app_outlined,
              color: context.colors.secondary,
              size: 32,
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'Select an item',
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Its details appear here.',
            style: theme.textTheme.bodyLarge?.copyWith(
              color: context.colors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
