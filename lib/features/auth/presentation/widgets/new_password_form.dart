import 'package:material_ui/material_ui.dart';

import 'package:arken/core/widgets/form_card.dart';
import 'package:arken/core/widgets/password_field.dart';
import 'package:arken/features/auth/domain/password_strength.dart';

import 'requirement_row.dart';
import 'strength_meter.dart';

/// "Master password" + "Type it again" in a card, the strength meter and
/// the requirement chips. Shared by setup, recovery and password change.
class NewPasswordForm extends StatelessWidget {
  const NewPasswordForm({
    super.key,
    required this.password,
    required this.confirm,
    required this.onChanged,
    required this.onSubmitted,
    this.enabled = true,
    this.autofocus = true,
    this.label = 'Master password',
  });

  final TextEditingController password;
  final TextEditingController confirm;
  final VoidCallback onChanged;
  final VoidCallback onSubmitted;
  final bool enabled;
  final bool autofocus;
  final String label;

  PasswordRequirements get checks =>
      PasswordRequirements.check(password.text, confirm.text);

  @override
  Widget build(BuildContext context) {
    final checks = this.checks;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FormCard(
          children: [
            PasswordField(
              label: label,
              controller: password,
              autofocus: autofocus,
              enabled: enabled,
              showVisibilityToggle: true,
              textInputAction: TextInputAction.next,
              onChanged: (_) => onChanged(),
            ),
            const SizedBox(height: 16),
            StrengthMeter(strength: checks.strength),
            const SizedBox(height: 18),
            PasswordField(
              label: 'Type it again',
              controller: confirm,
              enabled: enabled,
              onChanged: (_) => onChanged(),
              onSubmitted: (_) => onSubmitted(),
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
      ],
    );
  }
}
