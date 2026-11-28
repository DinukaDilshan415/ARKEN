import 'app_routes.dart';

/// Pure routing guard so it can be unit-tested without a router.
///
/// * No vault: only setup is reachable (restore comes after creating a
///   vault); the recovery-kit step requires a setup in progress.
/// * Locked: only unlock / recover.
/// * Unlocked: pre-unlock screens bounce to the dashboard, except the
///   recovery-kit step, which continues to biometric setup.
String? vaultRedirect({
  required String location,
  required bool hasVault,
  required bool isUnlocked,
  required bool setupInProgress,
}) {
  if (!hasVault) {
    if (location == AppRoutes.recoveryKit && !setupInProgress) {
      return AppRoutes.createPassword;
    }
    if (AppRoutes.onboarding.contains(location)) return null;
    return AppRoutes.createPassword;
  }

  if (!isUnlocked) {
    return AppRoutes.whileLocked.contains(location) ? null : AppRoutes.unlock;
  }

  if (location == AppRoutes.recoveryKit) return AppRoutes.setupBiometrics;
  if (location == AppRoutes.createPassword ||
      location == AppRoutes.unlock ||
      location == AppRoutes.recover) {
    return AppRoutes.dashboard;
  }
  return null;
}
