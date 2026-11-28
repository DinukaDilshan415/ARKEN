import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:arken/features/items/domain/item_category.dart';

import 'app_routes.dart';

/// The list shown next to an item on wide screens: where it was opened
/// from, else its own category, else "All items".
ItemCategory listCategoryFor(String? inCategory, String templateId) =>
    (inCategory == null ? null : ItemCategories.byId(inCategory)) ??
    ItemCategories.forTemplate(templateId) ??
    ItemCategories.everything;

/// Above this width the app uses the sidebar + list + detail layout.
const desktopBreakpoint = 800.0;

/// Below this (but above [desktopBreakpoint]) the sidebar shows icons only,
/// leaving room for the detail pane.
const compactSidebarBelow = 1100.0;

bool isWideLayout(BuildContext context) =>
    MediaQuery.sizeOf(context).width > desktopBreakpoint;

/// Vault navigation that works for both layouts: on phones pages stack (so
/// "back" works); on wide screens they replace each other and the panes
/// update in place.
abstract final class VaultNav {
  static void category(BuildContext context, String categoryId) =>
      _open(context, AppRoutes.category(categoryId));

  static void item(BuildContext context, String itemId, {String? inCategory}) =>
      _open(context, AppRoutes.itemDetail(itemId, inCategory: inCategory));

  static void edit(BuildContext context, String itemId, {String? inCategory}) =>
      _open(context, AppRoutes.editItem(itemId, inCategory: inCategory));

  static void add(BuildContext context, {String? templateId}) =>
      _open(context, AppRoutes.addItem(templateId: templateId));

  /// Leaves an item page: back on phones, to the item's category on wide
  /// screens (where there is no stack to pop).
  static void leaveItem(
    BuildContext context, {
    required String templateId,
    String? inCategory,
  }) {
    if (isWideLayout(context)) {
      final category =
          inCategory ?? ItemCategories.forTemplate(templateId)?.id ?? 'all';
      context.go(AppRoutes.category(category));
    } else if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.dashboard);
    }
  }

  static void _open(BuildContext context, String location) {
    if (isWideLayout(context)) {
      context.go(location);
    } else {
      context.push(location);
    }
  }
}
