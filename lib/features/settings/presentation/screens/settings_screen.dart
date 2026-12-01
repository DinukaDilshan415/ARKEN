import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:arken/core/database/database_provider.dart';
import 'package:arken/core/router/app_routes.dart';
import 'package:arken/core/utils/date_format.dart';
import 'package:arken/core/widgets/page_header.dart';
import 'package:arken/core/widgets/toasts.dart';
import 'package:arken/features/auth/domain/biometric_key_store.dart';
import 'package:arken/features/auth/presentation/controllers/auth_providers.dart';
import 'package:arken/features/auth/presentation/controllers/vault_controller.dart';
import 'package:arken/features/auth/presentation/widgets/erase_vault_dialog.dart';
import 'package:arken/features/settings/domain/app_settings.dart';
import 'package:arken/features/settings/presentation/controllers/settings_controller.dart';
import 'package:arken/features/settings/presentation/widgets/theme_picker.dart';
import 'package:arken/features/settings/presentation/widgets/auto_lock_sheet.dart';
import 'package:arken/features/settings/presentation/widgets/settings_tile.dart';
import 'package:arken/core/theme/arken_status_colors.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  Future<void> _pickAutoLock(BuildContext context, WidgetRef ref) async {
    final current = ref.read(settingsControllerProvider).autoLockDelay;
    final picked = await showAutoLockSheet(context, current: current);
    if (picked == null || picked == current) return;
    await ref
        .read(settingsControllerProvider.notifier)
        .setAutoLockDelay(picked);
  }

  Future<void> _toggleBiometrics(
    BuildContext context,
    WidgetRef ref,
    BiometricKind kind, {
    required bool enable,
  }) async {
    final vault = ref.read(vaultControllerProvider.notifier);
    if (!enable) {
      await vault.disableBiometrics();
      return;
    }
    final ok = await vault.enableBiometrics();
    if (!ok && context.mounted) {
      showMessage(context, 'Unlock with ${kind.label} was not turned on.');
    }
  }

  Future<void> _erase(BuildContext context, WidgetRef ref) async {
    if (!await confirmEraseVault(context) || !context.mounted) return;
    await ref.read(vaultEraserProvider)();
    ref.invalidate(settingsControllerProvider);
    if (context.mounted) context.go(AppRoutes.createPassword);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final settings = ref.watch(settingsControllerProvider);
    final biometricsOn = ref.watch(
      vaultControllerProvider.select((s) => s.biometricsEnabled),
    );
    final availability = ref.watch(biometricAvailabilityProvider).value;
    final kind = availability?.kind ?? BiometricKind.fingerprint;
    final canUseBiometrics = availability?.isAvailable ?? false;

    final delay = settings.autoLockDelay;
    final autoLockSubtitle = delay.duration == null
        ? 'Only when you lock it yourself'
        : 'After ${delay.label} of inactivity';

    return Scaffold(
      body: PageBody(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
          children: [
            Text(
              'Settings',
              style: theme.textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 20),
            const _PrivacyBanner(),
            const SizedBox(height: 24),
            const SettingsSection(
              title: 'Appearance',
              children: [ThemePicker()],
            ),
            const SizedBox(height: 28),
            SettingsSection(
              title: 'Security',
              children: [
                SettingsTile(
                  icon: Icons.timer_outlined,
                  title: 'Auto-lock',
                  subtitle: autoLockSubtitle,
                  trailing: SettingsValue(delay.label),
                  onTap: () => _pickAutoLock(context, ref),
                ),
                SettingsTile(
                  icon: Icons.visibility_off_outlined,
                  title: 'Lock when leaving the app',
                  subtitle: 'As soon as ARKEN goes to the background',
                  trailing: Switch(
                    value: settings.lockOnBackground,
                    onChanged: (v) => ref
                        .read(settingsControllerProvider.notifier)
                        .setLockOnBackground(enabled: v),
                  ),
                ),
                SettingsTile(
                  icon: kind == BiometricKind.face
                      ? Icons.face_retouching_natural
                      : Icons.fingerprint,
                  title: 'Unlock with ${kind.label}',
                  subtitle: canUseBiometrics || biometricsOn
                      ? 'Key released only after a successful scan'
                      : 'Not available on this device',
                  trailing: Switch(
                    value: biometricsOn,
                    onChanged: canUseBiometrics || biometricsOn
                        ? (v) =>
                              _toggleBiometrics(context, ref, kind, enable: v)
                        : null,
                  ),
                ),
                SettingsTile(
                  icon: Icons.content_paste_off_outlined,
                  title: 'Clipboard',
                  subtitle:
                      'Copied items clear after '
                      '${AppSettings.clipboardClearAfter.inSeconds} seconds '
                      'and when the vault locks',
                ),
                if (Platform.isAndroid)
                  const SettingsTile(
                    icon: Icons.screenshot_monitor_outlined,
                    title: 'Screen privacy',
                    subtitle: 'Screenshots and app previews are blocked',
                  ),
              ],
            ),
            const SizedBox(height: 28),
            SettingsSection(
              title: 'Backup',
              children: [
                SettingsTile(
                  icon: Icons.download_rounded,
                  title: 'Back up vault',
                  subtitle: settings.lastBackupAt == null
                      ? 'Encrypted .arken file · never backed up'
                      : 'Encrypted .arken file · last backup '
                            '${formatDaysAgo(settings.lastBackupAt!, DateTime.now()).toLowerCase()}',
                  trailing: const SettingsValue(''),
                  onTap: () => context.push(AppRoutes.backup),
                ),
                SettingsTile(
                  icon: Icons.restore_rounded,
                  title: 'Restore from backup',
                  trailing: const SettingsValue(''),
                  onTap: () => context.push(AppRoutes.restore),
                ),
              ],
            ),
            const SizedBox(height: 28),
            SettingsSection(
              title: 'Vault',
              children: [
                SettingsTile(
                  icon: Icons.category_outlined,
                  title: 'Categories',
                  subtitle: 'Add your own, show or hide built-in ones',
                  trailing: const SettingsValue(''),
                  onTap: () => context.push(AppRoutes.categories),
                ),
                SettingsTile(
                  icon: Icons.password_rounded,
                  title: 'Change master password',
                  trailing: const SettingsValue(''),
                  onTap: () => context.push(AppRoutes.changePassword),
                ),
                SettingsTile(
                  icon: Icons.key_rounded,
                  title: 'New Recovery Kit',
                  subtitle: 'Lost your kit? Make a new one (replaces it)',
                  trailing: const SettingsValue(''),
                  onTap: () => context.push(AppRoutes.newRecoveryKit),
                ),
                SettingsTile(
                  icon: Icons.delete_forever_outlined,
                  iconColor: context.colors.error,
                  title: 'Erase vault from this device',
                  onTap: () => _erase(context, ref),
                ),
              ],
            ),
            const SizedBox(height: 28),
            const SettingsSection(
              title: 'About',
              children: [
                SettingsTile(
                  icon: Icons.enhanced_encryption_outlined,
                  title: 'Encryption',
                  subtitle: 'XChaCha20-Poly1305 · Argon2id · libsodium',
                ),
                SettingsTile(
                  icon: Icons.phone_android_rounded,
                  title: 'Storage',
                  subtitle: 'Only on this device. No cloud, no account.',
                ),
              ],
            ),
            const SizedBox(height: 28),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: context.colors.secondary,
              ),
              onPressed: () =>
                  ref.read(vaultControllerProvider.notifier).lock(),
              icon: const Icon(Icons.lock_outline_rounded),
              label: const Text('Lock vault now'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Dark reminder that everything stays on this device.
class _PrivacyBanner extends StatelessWidget {
  const _PrivacyBanner();

  @override
  Widget build(BuildContext context) {
    final brand = context.brand;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      decoration: BoxDecoration(
        color: brand.hero,
        borderRadius: BorderRadius.circular(context.shapes.cardRadius + 4),
      ),
      child: Row(
        children: [
          Icon(Icons.verified_user_outlined, color: brand.heroHighlight),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              'Your vault lives only on this device. ARKEN has no servers '
              'and never sees your data.',
              style: Theme.of(context).textTheme.bodyLarge
                  ?.copyWith(color: brand.onHero, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}
