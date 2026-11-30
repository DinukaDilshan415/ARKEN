import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:arken/core/router/app_routes.dart';
import 'package:arken/core/utils/date_format.dart';
import 'package:arken/features/auth/presentation/controllers/recovery_kit_actions.dart';
import 'package:arken/core/widgets/arrow_label.dart';
import 'package:arken/core/widgets/auth_layout.dart';
import 'package:arken/core/widgets/step_header.dart';
import 'package:arken/features/auth/presentation/controllers/vault_setup_controller.dart';
import 'package:arken/features/auth/presentation/widgets/flow_title.dart';
import 'package:arken/features/auth/presentation/widgets/recovery_key_card.dart';
import 'package:arken/core/theme/arken_status_colors.dart';

/// Setup step 2: show the recovery key; the vault is only saved once the
/// user confirms they stored it.
class RecoveryKitScreen extends ConsumerStatefulWidget {
  const RecoveryKitScreen({super.key});

  @override
  ConsumerState<RecoveryKitScreen> createState() => _RecoveryKitScreenState();
}

class _RecoveryKitScreenState extends ConsumerState<RecoveryKitScreen> {
  var _confirmed = false;
  var _busy = false;

  void _back() {
    ref.read(vaultSetupProvider.notifier).discard();
    context.go(AppRoutes.createPassword);
  }

  Future<void> _continue() async {
    setState(() => _busy = true);
    try {
      await ref.read(vaultSetupProvider.notifier).complete();
      if (mounted) context.go(AppRoutes.setupBiometrics);
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not save the vault. Try again.')),
      );
    }
  }

  Future<void> _export(String displayKey, RecoveryKitOutput output) =>
      exportRecoveryKit(
        context,
        ref,
        displayKey: displayKey,
        output: output,
        created: ref.read(vaultSetupProvider)?.meta.createdAt,
      );

  @override
  Widget build(BuildContext context) {
    final setup = ref.watch(vaultSetupProvider);
    if (setup == null) return const SizedBox.shrink(); // router redirects
    final theme = Theme.of(context);

    return AuthLayout(
      footer: FilledButton(
        onPressed: _confirmed && !_busy ? _continue : null,
        child: _busy
            ? const SizedBox.square(
                dimension: 22,
                child: CircularProgressIndicator(strokeWidth: 2.5),
              )
            : const ArrowLabel('Set up fingerprint'),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          StepHeader(step: 2, totalSteps: 3, onBack: _busy ? null : _back),
          const SizedBox(height: 28),
          const FlowTitle(
            title: 'Your Recovery Kit',
            description:
                'Keep this key off your phone — printed, or written down '
                "somewhere safe. It's the only way to open your vault if you "
                'forget your password.',
          ),
          const SizedBox(height: 24),
          RecoveryKeyCard(
            displayKey: setup.recoveryKey.toDisplayString(),
            createdLabel:
                'Created ${formatDate(DateTime.now())} · keep private',
            onSavePdf: () => _export(
              setup.recoveryKey.toDisplayString(),
              RecoveryKitOutput.pdf,
            ),
            onPrint: () => _export(
              setup.recoveryKey.toDisplayString(),
              RecoveryKitOutput.print,
            ),
          ),
          const SizedBox(height: 28),
          MergeSemantics(
            child: InkWell(
              borderRadius: context.shapes.small,
              onTap: _busy
                  ? null
                  : () => setState(() => _confirmed = !_confirmed),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Checkbox(
                    value: _confirmed,
                    onChanged: _busy
                        ? null
                        : (v) => setState(() => _confirmed = v ?? false),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text(
                        "I've saved my Recovery Kit. I understand ARKEN "
                        "can't recover my vault without it.",
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: context.colors.onSurface.withValues(
                            alpha: 0.9,
                          ),
                          height: 1.45,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
