import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:arken/core/crypto/crypto.dart';
import 'package:arken/core/router/app_routes.dart';
import 'package:arken/core/widgets/auth_layout.dart';
import 'package:arken/core/widgets/password_field.dart';
import 'package:arken/features/auth/domain/biometric_key_store.dart';
import 'package:arken/features/auth/presentation/controllers/auth_providers.dart';
import 'package:arken/features/auth/presentation/controllers/vault_controller.dart';
import 'package:arken/features/auth/presentation/widgets/brand_header.dart';
import 'package:arken/core/theme/arken_status_colors.dart';

class UnlockScreen extends ConsumerStatefulWidget {
  const UnlockScreen({super.key});

  @override
  ConsumerState<UnlockScreen> createState() => _UnlockScreenState();
}

class _UnlockScreenState extends ConsumerState<UnlockScreen> {
  final _password = TextEditingController();
  String? _error;
  var _busy = false;

  @override
  void dispose() {
    _password.clear();
    _password.dispose();
    super.dispose();
  }

  Future<void> _unlockWithPassword() async {
    if (_busy) return;
    if (_password.text.isEmpty) {
      setState(() => _error = 'Enter your master password');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(vaultControllerProvider.notifier)
          .unlockWithPassword(_password.text);
      _password.clear(); // router redirects to the dashboard
    } on DecryptionFailedException {
      _setError('Incorrect master password');
    } catch (_) {
      _setError('Could not unlock the vault');
    }
  }

  Future<void> _unlockWithBiometrics() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await ref
        .read(vaultControllerProvider.notifier)
        .unlockWithBiometrics();
    if (!mounted) return;
    switch (result) {
      case BiometricUnlockResult.success:
        break;
      case BiometricUnlockResult.cancelled:
        setState(() => _busy = false);
      case BiometricUnlockResult.invalidated:
        setState(() => _busy = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Biometric unlock was reset. Use your master password, then '
              'turn it on again in Settings.',
            ),
          ),
        );
    }
  }

  /// Restoring re-encrypts items with the vault key, so it happens after
  /// unlocking (Settings → Back up vault → Restore).
  Future<void> _explainRestore() => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Restore from backup'),
      content: const Text(
        'Unlock your vault first, then open Settings → Back up vault → '
        'Restore from a .arken file.\n\n'
        'Setting up a new device? Create a new vault, then restore the '
        'backup with “Replace everything”.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('OK'),
        ),
      ],
    ),
  );

  void _setError(String message) {
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = message;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final biometricsEnabled = ref.watch(
      vaultControllerProvider.select((s) => s.biometricsEnabled),
    );
    final kind =
        ref.watch(biometricAvailabilityProvider).value?.kind ??
        BiometricKind.fingerprint;

    return AuthLayout(
      footer: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.shield_outlined,
            size: 18,
            color: context.colors.onSurfaceVariant,
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              'Encrypted · stored only on this device',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: context.colors.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 56),
          const BrandHeader(),
          const Spacer(),
          const SizedBox(height: 48),
          PasswordField(
            label: 'Master password',
            controller: _password,
            showLockIcon: true,
            showVisibilityToggle: true,
            autofocus: !biometricsEnabled,
            enabled: !_busy,
            errorText: _error,
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
            onSubmitted: (_) => _unlockWithPassword(),
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _busy ? null : _unlockWithPassword,
            child: _busy
                ? const SizedBox.square(
                    dimension: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  )
                : const Text('Unlock Vault'),
          ),
          if (biometricsEnabled) ...[
            const SizedBox(height: 20),
            OutlinedButton.icon(
              onPressed: _busy ? null : _unlockWithBiometrics,
              icon: Icon(
                kind == BiometricKind.face
                    ? Icons.face_retouching_natural
                    : Icons.fingerprint,
                color: context.colors.secondary,
              ),
              label: Text('Unlock with ${kind.label}'),
            ),
          ],
          const SizedBox(height: 16),
          // Wrap (not Row) so large text sizes stack instead of overflowing.
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            children: [
              TextButton(
                onPressed: _busy ? null : () => context.go(AppRoutes.recover),
                child: const Text('Forgot password?'),
              ),
              TextButton(
                onPressed: _busy ? null : _explainRestore,
                child: const Text('Restore from backup'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
