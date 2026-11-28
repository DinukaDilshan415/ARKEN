import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:arken/core/router/app_routes.dart';
import 'package:arken/core/widgets/placeholder_view.dart';

/// "Forgot password?" – unlock with the recovery key and set a new master
/// password. Placeholder until that flow is built.
class RecoverScreen extends StatelessWidget {
  const RecoverScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return PlaceholderView(
      title: 'Recover vault',
      subtitle: 'Unlock with your recovery key.',
      actions: [('Back to unlock', () => context.go(AppRoutes.unlock))],
    );
  }
}
