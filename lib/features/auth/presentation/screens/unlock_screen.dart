import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:arken/core/crypto/crypto.dart';
import 'package:arken/core/router/app_routes.dart';
import 'package:arken/core/theme/arken_status_colors.dart';
import 'package:arken/core/theme/arken_theme.dart';
import 'package:arken/core/widgets/password_field.dart';
import 'package:arken/features/auth/domain/biometric_key_store.dart';
import 'package:arken/features/auth/presentation/controllers/auth_providers.dart';
import 'package:arken/features/auth/presentation/controllers/vault_controller.dart';
import 'package:arken/features/auth/presentation/widgets/brand_header.dart';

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
    final biometricsEnabled = ref.watch(
      vaultControllerProvider.select((s) => s.biometricsEnabled),
    );
    final kind =
        ref.watch(biometricAvailabilityProvider).value?.kind ??
        BiometricKind.fingerprint;

    final form = _UnlockForm(
      password: _password,
      busy: _busy,
      error: _error,
      biometricsEnabled: biometricsEnabled,
      kind: kind,
      onChanged: () {
        if (_error != null) setState(() => _error = null);
      },
      onUnlock: _unlockWithPassword,
      onBiometrics: _unlockWithBiometrics,
      onRecover: () => context.go(AppRoutes.recover),
      onRestore: _explainRestore,
    );

    if (MediaQuery.sizeOf(context).width >= 800) {
      // Desktop: hero card on the left, form on the right.
      return Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                const Expanded(
                  child: SingleChildScrollView(
                    child: BrandHeader(bottomOnly: false),
                  ),
                ),
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(32),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 440),
                        child: form,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    // Phone: hero panel on top, form below, links pinned to the bottom when
    // there is room. The column is at least screen-tall and `spaceBetween`
    // pushes the links down; no IntrinsicHeight, so no overflow when real
    // fonts or text scaling measure differently.
    return Scaffold(
      body: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const BrandHeader(),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 32, 24, 0),
                      child: form.copyWith(section: _UnlockSection.top),
                    ),
                  ],
                ),
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 32, 24, 16),
                    child: form.copyWith(section: _UnlockSection.footer),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

enum _UnlockSection { all, top, footer }

/// "Welcome back", the password field, Unlock + fingerprint buttons
/// ([_UnlockSection.top]) and the recovery / restore links with the
/// on-device note ([_UnlockSection.footer]).
class _UnlockForm extends StatelessWidget {
  const _UnlockForm({
    required this.password,
    required this.busy,
    required this.error,
    required this.biometricsEnabled,
    required this.kind,
    required this.onChanged,
    required this.onUnlock,
    required this.onBiometrics,
    required this.onRecover,
    required this.onRestore,
    this.section = _UnlockSection.all,
  });

  final _UnlockSection section;
  final TextEditingController password;
  final bool busy;
  final String? error;
  final bool biometricsEnabled;
  final BiometricKind kind;
  final VoidCallback onChanged;
  final VoidCallback onUnlock;
  final VoidCallback onBiometrics;
  final VoidCallback onRecover;
  final VoidCallback onRestore;

  _UnlockForm copyWith({required _UnlockSection section}) => _UnlockForm(
    password: password,
    busy: busy,
    error: error,
    biometricsEnabled: biometricsEnabled,
    kind: kind,
    onChanged: onChanged,
    onUnlock: onUnlock,
    onBiometrics: onBiometrics,
    onRecover: onRecover,
    onRestore: onRestore,
    section: section,
  );

  @override
  Widget build(BuildContext context) => switch (section) {
    _UnlockSection.top => _top(context),
    _UnlockSection.footer => _footer(context),
    _UnlockSection.all => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [_top(context), const SizedBox(height: 32), _footer(context)],
    ),
  };

  Widget _top(BuildContext context) {
    final theme = Theme.of(context);
    final muted = context.colors.onSurfaceVariant;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Welcome back',
          style: theme.textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Enter your master password to open your vault.',
          style: theme.textTheme.bodyLarge?.copyWith(color: muted),
        ),
        const SizedBox(height: 24),
        PasswordField(
          label: 'Master password',
          showLabel: false,
          controller: password,
          showVisibilityToggle: true,
          autofocus: !biometricsEnabled,
          enabled: !busy,
          errorText: error,
          onChanged: (_) => onChanged(),
          onSubmitted: (_) => onUnlock(),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: FilledButton(
                onPressed: busy ? null : onUnlock,
                child: busy
                    ? const SizedBox.square(
                        dimension: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.5),
                      )
                    : const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(child: Text('Unlock vault')),
                          SizedBox(width: 10),
                          Icon(Icons.arrow_forward_rounded),
                        ],
                      ),
              ),
            ),
            if (biometricsEnabled) ...[
              const SizedBox(width: 12),
              IconButton(
                tooltip: 'Unlock with ${kind.label}',
                onPressed: busy ? null : onBiometrics,
                style: IconButton.styleFrom(
                  backgroundColor: context.brand.hero,
                  foregroundColor: context.brand.heroHighlight,
                  fixedSize: const Size.square(ArkenTheme.controlHeight),
                  shape: RoundedRectangleBorder(
                    borderRadius: context.shapes.iconButton(
                      ArkenTheme.controlHeight,
                    ),
                  ),
                ),
                icon: Icon(
                  kind == BiometricKind.face
                      ? Icons.face_retouching_natural
                      : Icons.fingerprint,
                  size: 28,
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }

  Widget _footer(BuildContext context) {
    final theme = Theme.of(context);
    final muted = context.colors.onSurfaceVariant;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Wrap (not Row) so large text sizes stack instead of overflowing.
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          children: [
            TextButton(
              onPressed: busy ? null : onRecover,
              child: const Text(
                'Use Recovery Kit',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            TextButton(
              onPressed: busy ? null : onRestore,
              child: const Text(
                'Restore backup',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.verified_user_outlined, size: 18, color: muted),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                'Stored only on this device · never uploaded',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(color: muted),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
