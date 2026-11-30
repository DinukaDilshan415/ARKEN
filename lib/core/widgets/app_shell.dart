import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:arken/core/router/app_routes.dart';
import 'package:arken/core/router/navigation.dart';

import 'app_sidebar.dart';

import 'package:arken/core/theme/arken_status_colors.dart';

/// Tab scaffold: bottom bar with a raised "add" button on phones, the
/// [AppSidebar] on wide screens (see `desktopBreakpoint`).
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  /// Tab routes in branch order (matches the router).
  static const _routes = [
    AppRoutes.dashboard,
    AppRoutes.search,
    AppRoutes.security,
    AppRoutes.settings,
  ];

  static const _tabs = [
    (Icons.home_outlined, Icons.home_rounded, 'Home'),
    (Icons.search_rounded, Icons.search_rounded, 'Search'),
    (Icons.shield_outlined, Icons.shield_rounded, 'Security'),
    (Icons.settings_outlined, Icons.settings_rounded, 'Settings'),
  ];

  void _select(int index) => navigationShell.goBranch(
    index,
    initialLocation: index == navigationShell.currentIndex,
  );

  void _add(BuildContext context) => VaultNav.add(context);

  @override
  Widget build(BuildContext context) {
    if (isWideLayout(context)) {
      return Scaffold(
        body: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppSidebar(selected: _routes[navigationShell.currentIndex]),
            const VerticalDivider(width: 1),
            Expanded(child: navigationShell),
          ],
        ),
      );
    }

    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: _BottomBar(
        currentIndex: navigationShell.currentIndex,
        onSelect: _select,
        onAdd: () => _add(context),
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({
    required this.currentIndex,
    required this.onSelect,
    required this.onAdd,
  });

  final int currentIndex;
  final ValueChanged<int> onSelect;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    Widget tab(int i) {
      final (icon, selected, label) = AppShell._tabs[i];
      return Expanded(
        child: _NavItem(
          icon: currentIndex == i ? selected : icon,
          label: label,
          selected: currentIndex == i,
          onTap: () => onSelect(i),
        ),
      );
    }

    final shapes = context.shapes;
    final wideEnoughForLabel =
        MediaQuery.sizeOf(context).width >= 360 &&
        MediaQuery.textScalerOf(context).scale(16) <= 20;
    // Floating dark hero bar; the add button wears the palette's accent.
    final OutlinedBorder addShape = shapes.pill
        ? const StadiumBorder()
        : RoundedRectangleBorder(borderRadius: shapes.small);
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
        child: Material(
          color: context.brand.hero,
          shape: shapes.pill
              ? const StadiumBorder()
              : RoundedRectangleBorder(borderRadius: shapes.card),
          clipBehavior: Clip.antiAlias,
          child: SizedBox(
            height: 70,
            child: Row(
              children: [
                tab(0),
                tab(1),
                Expanded(
                  flex: wideEnoughForLabel ? 2 : 1,
                  child: Center(
                    child: Semantics(
                      button: true,
                      label: 'Add item',
                      excludeSemantics: true,
                      child: Material(
                        color: context.colors.tertiary,
                        shape: addShape,
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: onAdd,
                          child: SizedBox(
                            height: 52,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 18,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.add_rounded,
                                    size: 26,
                                    color: context.colors.onTertiary,
                                  ),
                                  if (wideEnoughForLabel) ...[
                                    const SizedBox(width: 6),
                                    Text(
                                      'Add',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium
                                          ?.copyWith(
                                            color: context.colors.onTertiary,
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                tab(2),
                tab(3),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final brand = context.brand;
    return Semantics(
      selected: selected,
      button: true,
      label: label,
      excludeSemantics: true,
      child: Tooltip(
        message: label,
        child: InkResponse(
          onTap: onTap,
          radius: 30,
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: selected ? brand.heroTile : Colors.transparent,
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                size: 26,
                color: selected ? brand.heroAccent : brand.heroMuted,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
