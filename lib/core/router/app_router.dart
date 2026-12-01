import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:arken/core/widgets/app_shell.dart';
import 'package:arken/features/auth/presentation/controllers/vault_controller.dart';
import 'package:arken/features/auth/presentation/controllers/vault_setup_controller.dart';
import 'package:arken/features/auth/presentation/screens/biometric_setup_screen.dart';
import 'package:arken/features/auth/presentation/screens/create_password_screen.dart';
import 'package:arken/features/auth/presentation/screens/recover_screen.dart';
import 'package:arken/features/auth/presentation/screens/recovery_kit_screen.dart';
import 'package:arken/features/auth/presentation/screens/unlock_screen.dart';
import 'package:arken/features/backup/presentation/screens/backup_screen.dart';
import 'package:arken/features/backup/presentation/screens/restore_screen.dart';
import 'package:arken/features/dashboard/presentation/screens/dashboard_screen.dart';
import 'package:arken/features/items/presentation/screens/attachment_viewer_screen.dart';
import 'package:arken/features/items/presentation/screens/item_history_screen.dart';
import 'package:arken/features/settings/presentation/screens/change_password_screen.dart';
import 'package:arken/features/settings/presentation/screens/new_recovery_kit_screen.dart';
import 'package:arken/features/items/presentation/screens/item_version_screen.dart';
import 'package:arken/features/items/presentation/screens/category_editor_screen.dart';
import 'package:arken/features/items/presentation/screens/category_list_screen.dart';
import 'package:arken/features/items/presentation/screens/manage_categories_screen.dart';
import 'package:arken/features/items/presentation/screens/item_detail_screen.dart';
import 'package:arken/features/items/presentation/screens/item_form_screen.dart';
import 'package:arken/features/items/presentation/screens/search_screen.dart';
import 'package:arken/features/security/presentation/screens/security_screen.dart';
import 'package:arken/features/settings/presentation/screens/settings_screen.dart';

import 'app_routes.dart';
import 'navigation.dart';
import 'vault_redirect.dart';

/// App router. Guards every navigation with [vaultRedirect] and re-runs it
/// whenever the vault is created, locked or unlocked.
///
/// Tabs (Home, Search, Security, Settings) live in a [StatefulShellRoute]
/// so each keeps its state; item pages open full-screen on top.
final appRouterProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier(0);
  ref.listen(
    vaultControllerProvider.select((s) => (s.hasVault, s.isUnlocked)),
    (_, _) => refresh.value++,
  );

  GoRoute page(String path, Widget Function(GoRouterState) build) =>
      GoRoute(path: path, builder: (context, state) => build(state));

  /// Vault pages: on wide screens they are panes of one workspace, so
  /// switching between them must not animate like a new screen.
  GoRoute vaultPage(String path, Widget Function(GoRouterState) build) =>
      GoRoute(
        path: path,
        pageBuilder: (context, state) => isWideLayout(context)
            ? NoTransitionPage(key: state.pageKey, child: build(state))
            : MaterialPage(key: state.pageKey, child: build(state)),
      );

  final router = GoRouter(
    initialLocation: AppRoutes.unlock,
    refreshListenable: refresh,
    redirect: (context, state) {
      final vault = ref.read(vaultControllerProvider);
      return vaultRedirect(
        location: state.matchedLocation,
        hasVault: vault.hasVault,
        isUnlocked: vault.isUnlocked,
        setupInProgress: ref.read(vaultSetupProvider) != null,
      );
    },
    routes: [
      page(AppRoutes.unlock, (_) => const UnlockScreen()),
      page(AppRoutes.recover, (_) => const RecoverScreen()),
      page(AppRoutes.createPassword, (_) => const CreatePasswordScreen()),
      page(AppRoutes.recoveryKit, (_) => const RecoveryKitScreen()),
      page(AppRoutes.setupBiometrics, (_) => const BiometricSetupScreen()),
      page(AppRoutes.restore, (_) => const RestoreScreen()),
      page(AppRoutes.backup, (_) => const BackupScreen()),
      page(AppRoutes.changePassword, (_) => const ChangePasswordScreen()),
      page(AppRoutes.newRecoveryKit, (_) => const NewRecoveryKitScreen()),
      page(AppRoutes.categories, (_) => const ManageCategoriesScreen()),
      page(AppRoutes.newCategory, (_) => const CategoryEditorScreen()),
      page(
        '/settings/categories/edit/:categoryId',
        (s) => CategoryEditorScreen(categoryId: s.pathParameters['categoryId']),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => AppShell(navigationShell: shell),
        branches: [
          for (final (path, screen) in const [
            (AppRoutes.dashboard, DashboardScreen()),
            (AppRoutes.search, SearchScreen()),
            (AppRoutes.security, SecurityScreen()),
            (AppRoutes.settings, SettingsScreen()),
          ])
            StatefulShellBranch(routes: [page(path, (_) => screen)]),
        ],
      ),
      vaultPage(
        '/category/:categoryId',
        (s) => CategoryListScreen(categoryId: s.pathParameters['categoryId']!),
      ),
      // 'add' must come before ':itemId' so it isn't treated as an id.
      vaultPage(
        AppRoutes.addItemPath,
        (s) => ItemFormScreen(
          initialTemplateId: s.uri.queryParameters['template'],
        ),
      ),
      vaultPage(
        '/items/:itemId',
        (s) => ItemDetailScreen(
          itemId: s.pathParameters['itemId']!,
          inCategory: s.uri.queryParameters['in'],
        ),
      ),
      vaultPage(
        '/items/:itemId/edit',
        (s) => ItemFormScreen(
          itemId: s.pathParameters['itemId'],
          inCategory: s.uri.queryParameters['in'],
        ),
      ),
      page(
        '/items/:itemId/history',
        (s) => ItemHistoryScreen(itemId: s.pathParameters['itemId']!),
      ),
      page(
        '/items/:itemId/history/:versionId',
        (s) => ItemVersionScreen(
          itemId: s.pathParameters['itemId']!,
          versionId: s.pathParameters['versionId']!,
        ),
      ),
      page(
        '/items/:itemId/attachments/:attachmentId',
        (s) => AttachmentViewerScreen(
          itemId: s.pathParameters['itemId']!,
          attachmentId: s.pathParameters['attachmentId']!,
        ),
      ),
    ],
  );
  ref.onDispose(() {
    router.dispose();
    refresh.dispose();
  });
  return router;
});
