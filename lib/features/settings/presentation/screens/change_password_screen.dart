import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:arken/core/widgets/arrow_label.dart';
import 'package:arken/core/widgets/auth_layout.dart';
import 'package:arken/core/widgets/form_card.dart';
import 'package:arken/core/widgets/page_header.dart';
import 'package:arken/core/widgets/password_field.dart';
import 'package:arken/core/widgets/toasts.dart';
import 'package:arken/features/auth/domain/password_strength.dart';
import 'package:arken/features/auth/presentation/controllers/vault_controller.dart';
import 'package:arken/features/auth/presentation/widgets/flow_title.dart';
import 'package:arken/features/auth/presentation/widgets/new_password_form.dart';

/// Settings → Change master password. Needs the current password; the
/// vault key (and every item) stays the same, only its wrapping changes.
class ChangePasswordScreen extends ConsumerStatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  ConsumerState<ChangePasswordScreen> createState() =>
      _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends ConsumerState<ChangePasswordScreen> {
  final _current = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  String? _currentError;
  var _busy = false;

  @override
  void dispose() {
    for (final c in [_current, _password, _confirm]) {
      c.clear();
      c.dispose();
    }
    super.dispose();
  }

  bool get _ready =>
      _current.text.isNotEmpty &&
      PasswordRequirements.check(_password.text, _confirm.text).isAcceptable;

  Future<void> _save() async {
    if (!_ready || _busy) return;
    setState(() {
      _busy = true;
      _currentError = null;
    });
    try {
      await ref
          .read(vaultControllerProvider.notifier)
          .changeMasterPassword(
            currentPassword: _current.text,
            newPassword: _password.text,
          );
      if (!mounted) return;
      showSuccessToast(context, 'Master password changed');
      goBack(context);
    } on WrongMasterPasswordException {
      if (mounted) {
        setState(() {
          _busy = false;
          _currentError = 'That isn’t your current master password';
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      showMessage(context, 'Could not change the password. Try again.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      footer: FilledButton(
        onPressed: _ready && !_busy ? _save : null,
        child: _busy
            ? const SizedBox.square(
                dimension: 22,
                child: CircularProgressIndicator(strokeWidth: 2.5),
              )
            : const ArrowLabel('Change password'),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Row(children: [BackSquareButton()]),
          const SizedBox(height: 28),
          const FlowTitle(
            title: 'Change master password',
            description:
                'Your items stay exactly as they are. Your Recovery Kit '
                'keeps working.',
          ),
          const SizedBox(height: 24),
          FormCard(
            children: [
              PasswordField(
                label: 'Current master password',
                controller: _current,
                autofocus: true,
                enabled: !_busy,
                errorText: _currentError,
                textInputAction: TextInputAction.next,
                onChanged: (_) => setState(() => _currentError = null),
              ),
            ],
          ),
          const SizedBox(height: 16),
          NewPasswordForm(
            password: _password,
            confirm: _confirm,
            enabled: !_busy,
            autofocus: false,
            label: 'New master password',
            onChanged: () => setState(() {}),
            onSubmitted: _save,
          ),
        ],
      ),
    );
  }
}
