import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:arken/core/router/app_routes.dart';

import 'square_icon_button.dart';

/// Pops if possible, otherwise returns to the dashboard (e.g. after a
/// deep link or app restart).
void goBack(BuildContext context) {
  if (context.canPop()) {
    context.pop();
  } else {
    context.go(AppRoutes.dashboard);
  }
}

/// Rounded back button used at the top of full-screen pages.
class BackSquareButton extends StatelessWidget {
  const BackSquareButton({super.key});

  @override
  Widget build(BuildContext context) => SquareIconButton(
    icon: Icons.chevron_left_rounded,
    tooltip: 'Back',
    bordered: true,
    size: 52,
    onPressed: () => goBack(context),
  );
}

/// Centers page content and caps its width on large screens.
class PageBody extends StatelessWidget {
  const PageBody({super.key, required this.child, this.maxWidth = 680});

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    ),
  );
}
