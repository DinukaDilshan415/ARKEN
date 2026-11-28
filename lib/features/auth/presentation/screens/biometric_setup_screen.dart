import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:arken/core/router/app_routes.dart';
import 'package:arken/core/widgets/auth_layout.dart';
import 'package:arken/core/widgets/step_header.dart';
import 'package:arken/features/auth/domain/biometric_key_store.dart';
import 'package:arken/features/auth/presentation/controllers/auth_providers.dart';
import 'package:arken/features/auth/presentation/controllers/vault_controller.dart';
import 'package:arken/features/auth/presentation/widgets/flow_title.dart';
import 'package:arken/core/theme/arken_status_colors.dart';

/// Setup step 3: optionally enable biometric unlock.
class BiometricSetupScreen extends ConsumerStatefulWidget {
  const BiometricSetupScreen({super.key});

  @override
  ConsumerState<BiometricSetupScreen> createState() =>
      _BiometricSetupScreenState();
}

class _BiometricSetupScreenState extends ConsumerState<BiometricSetupScreen> {
  var _busy = false;

  Future<void> _enable(BiometricKind kind) async {
    setState(() => _busy = true);
    final ok = await ref
        .read(vaultControllerProvider.notifier)
        .enableBiometrics();
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) {
      context.go(AppRoutes.dashboard);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${_title(kind)} was not set up.')),
      );
    }
  }

  static String _title(BiometricKind kind) => switch (kind) {
    BiometricKind.windowsHello => 'Windows Hello',
    BiometricKind.face => 'Face unlock',
    BiometricKind.fingerprint => 'Fingerprint unlock',
    BiometricKind.generic => 'Biometric unlock',
  };

  @override
  Widget build(BuildContext context) {
    final availability = ref.watch(biometricAvailabilityProvider);
    final kind = availability.value?.kind;
    final available = availability.value?.isAvailable ?? false;

    return AuthLayout(
      footer: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (available && kind != null) ...[
            FilledButton(
              onPressed: _busy ? null : () => _enable(kind),
              child: Text('Enable ${_title(kind).toLowerCase()}'),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: _busy ? null : () => context.go(AppRoutes.dashboard),
              child: const Text('Skip for now'),
            ),
          ] else
            FilledButton(
              onPressed: availability.isLoading
                  ? null
                  : () => context.go(AppRoutes.dashboard),
              child: const Text('Finish'),
            ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const StepHeader(step: 3, totalSteps: 3),
          const SizedBox(height: 40),
          FlowTitle(
            title: available && kind != null
                ? 'Unlock with ${kind.label}'
                : 'You’re all set',
            description: available
                ? 'Open ARKEN with a touch instead of typing your master '
                      'password. Your vault key stays in this device’s secure '
                      'hardware and is released only after a successful scan.'
                : 'Biometric unlock isn’t available on this device. You’ll '
                      'unlock ARKEN with your master password.',
          ),
          const SizedBox(height: 48),
          Center(
            child: Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                color: context.colors.surfaceContainer,
                shape: BoxShape.circle,
                border: Border.all(color: context.colors.outlineVariant),
              ),
              child: Icon(
                kind == BiometricKind.face
                    ? Icons.face_retouching_natural
                    : available
                    ? Icons.fingerprint
                    : Icons.verified_user_outlined,
                size: 64,
                color: context.colors.secondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
