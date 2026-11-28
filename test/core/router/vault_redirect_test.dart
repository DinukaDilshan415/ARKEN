import 'package:arken/core/router/app_routes.dart';
import 'package:arken/core/router/vault_redirect.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  String? go(
    String location, {
    bool hasVault = false,
    bool isUnlocked = false,
    bool setupInProgress = false,
  }) => vaultRedirect(
    location: location,
    hasVault: hasVault,
    isUnlocked: isUnlocked,
    setupInProgress: setupInProgress,
  );

  final protected = [
    AppRoutes.dashboard,
    AppRoutes.search,
    AppRoutes.security,
    AppRoutes.settings,
    AppRoutes.category('passwords'),
    AppRoutes.addItemPath,
    AppRoutes.itemDetail('abc'),
    AppRoutes.editItem('abc'),
    AppRoutes.backup,
    AppRoutes.restore,
    AppRoutes.setupBiometrics,
  ];

  group('no vault', () {
    test('everything except setup goes to create-password', () {
      for (final loc in [...protected, AppRoutes.unlock, AppRoutes.recover]) {
        expect(go(loc), AppRoutes.createPassword, reason: loc);
      }
      expect(go(AppRoutes.createPassword), isNull);
    });

    test('recovery-kit needs a setup in progress', () {
      expect(go(AppRoutes.recoveryKit), AppRoutes.createPassword);
      expect(go(AppRoutes.recoveryKit, setupInProgress: true), isNull);
    });
  });

  group('locked', () {
    test('protected and setup routes go to unlock', () {
      for (final loc in [
        ...protected,
        AppRoutes.createPassword,
        AppRoutes.recoveryKit,
      ]) {
        expect(go(loc, hasVault: true), AppRoutes.unlock, reason: loc);
      }
    });

    test('unlock and recover are allowed', () {
      for (final loc in AppRoutes.whileLocked) {
        expect(go(loc, hasVault: true), isNull, reason: loc);
      }
    });
  });

  group('unlocked', () {
    test('protected routes are allowed', () {
      for (final loc in protected) {
        expect(go(loc, hasVault: true, isUnlocked: true), isNull, reason: loc);
      }
    });

    test('pre-unlock screens go to the dashboard', () {
      for (final loc in [
        AppRoutes.unlock,
        AppRoutes.recover,
        AppRoutes.createPassword,
      ]) {
        expect(
          go(loc, hasVault: true, isUnlocked: true),
          AppRoutes.dashboard,
          reason: loc,
        );
      }
    });

    test('finishing the recovery kit continues to biometric setup', () {
      expect(
        go(AppRoutes.recoveryKit, hasVault: true, isUnlocked: true),
        AppRoutes.setupBiometrics,
      );
    });
  });
}
