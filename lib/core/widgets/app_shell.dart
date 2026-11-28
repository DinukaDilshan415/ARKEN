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

    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.colors.surface,
        border: Border(top: BorderSide(color: context.colors.outlineVariant)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 72,
          child: Row(
            children: [
              tab(0),
              tab(1),
              Expanded(
                child: Center(
                  child: Semantics(
                    button: true,
                    label: 'Add item',
                    child: Material(
                      color: context.colors.primary,
                      borderRadius: BorderRadius.circular(18),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(18),
                        onTap: onAdd,
                        child: SizedBox.square(
                          dimension: 54,
                          child: Icon(
                            Icons.add_rounded,
                            size: 30,
                            color: context.colors.onPrimary,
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
    final color = selected
        ? context.colors.secondary
        : context.colors.onSurfaceVariant;
    return Semantics(
      selected: selected,
      button: true,
      child: InkResponse(
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color),
            const SizedBox(height: 4),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelMedium
                  ?.copyWith(color: color),
            ),
          ],
        ),
      ),
    );
  }
}
