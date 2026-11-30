import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:arken/core/router/app_routes.dart';
import 'package:arken/core/widgets/arrow_label.dart';
import 'package:arken/core/widgets/auth_layout.dart';
import 'package:arken/core/widgets/form_card.dart';
import 'package:arken/core/widgets/password_field.dart';
import 'package:arken/core/widgets/step_header.dart';
import 'package:arken/features/auth/domain/password_strength.dart';
import 'package:arken/features/auth/presentation/controllers/vault_setup_controller.dart';
import 'package:arken/features/auth/presentation/widgets/flow_title.dart';
import 'package:arken/features/auth/presentation/widgets/requirement_row.dart';
import 'package:arken/features/auth/presentation/widgets/strength_meter.dart';
import 'package:arken/features/auth/presentation/widgets/warning_banner.dart';

/// Setup step 1: choose and confirm the master password.
class CreatePasswordScreen extends ConsumerStatefulWidget {
  const CreatePasswordScreen({super.key});

  @override
  ConsumerState<CreatePasswordScreen> createState() =>
      _CreatePasswordScreenState();
}

class _CreatePasswordScreenState extends ConsumerState<CreatePasswordScreen> {
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  var _busy = false;

  PasswordRequirements get _checks =>
      PasswordRequirements.check(_password.text, _confirm.text);

  @override
  void dispose() {
    _password.clear();
    _confirm.clear();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _continue() async {
    if (!_checks.isAcceptable || _busy) return;
    setState(() => _busy = true);
    try {
      await ref.read(vaultSetupProvider.notifier).start(_password.text);
      if (!mounted) return;
      _password.clear();
      _confirm.clear();
      context.go(AppRoutes.recoveryKit);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not create the vault. Try again.')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final checks = _checks;
    return AuthLayout(
      footer: FilledButton(
        onPressed: checks.isAcceptable && !_busy ? _continue : null,
        child: _busy
            ? const SizedBox.square(
                dimension: 22,
                child: CircularProgressIndicator(strokeWidth: 2.5),
              )
            : const ArrowLabel('Continue'),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const StepHeader(step: 1, totalSteps: 3),
          const SizedBox(height: 28),
          const FlowTitle(
            title: 'Choose your master password',
            description:
                'One password opens your whole vault. A short sentence '
                "you'll remember works best.",
          ),
          const SizedBox(height: 24),
          FormCard(
            children: [
              PasswordField(
                label: 'Master password',
                controller: _password,
                autofocus: true,
                enabled: !_busy,
                showVisibilityToggle: true,
                textInputAction: TextInputAction.next,
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 16),
              StrengthMeter(strength: checks.strength),
              const SizedBox(height: 18),
              PasswordField(
                label: 'Type it again',
                controller: _confirm,
                enabled: !_busy,
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => _continue(),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              RequirementChip(
                label: '${PasswordRequirements.minLength}+ characters',
                met: checks.longEnough,
              ),
              RequirementChip(
                label: 'Numbers & symbols',
                met: checks.hasNumbersAndSymbols,
              ),
              RequirementChip(label: 'Both match', met: checks.matches),
            ],
          ),
          const SizedBox(height: 24),
          const WarningBanner(
            message:
                "ARKEN can't reset this password. Next you'll save a "
                'Recovery Kit — your only way back in if you forget it.',
          ),
        ],
      ),
    );
  }
}
