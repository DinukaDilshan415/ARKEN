import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:arken/core/utils/date_format.dart';
import 'package:arken/core/widgets/auth_layout.dart';
import 'package:arken/core/widgets/form_card.dart';
import 'package:arken/core/widgets/page_header.dart';
import 'package:arken/core/widgets/password_field.dart';
import 'package:arken/core/widgets/toasts.dart';
import 'package:arken/features/auth/presentation/controllers/recovery_kit_actions.dart';
import 'package:arken/features/auth/presentation/controllers/vault_controller.dart';
import 'package:arken/features/auth/presentation/widgets/flow_title.dart';
import 'package:arken/features/auth/presentation/widgets/recovery_key_card.dart';
import 'package:arken/features/auth/presentation/widgets/warning_banner.dart';

/// Settings → New Recovery Kit. Confirms the master password, replaces the
/// recovery key (the old kit stops working) and shows the new one once,
/// with Save PDF / Print.
class NewRecoveryKitScreen extends ConsumerStatefulWidget {
  const NewRecoveryKitScreen({super.key});

  @override
  ConsumerState<NewRecoveryKitScreen> createState() =>
      _NewRecoveryKitScreenState();
}

class _NewRecoveryKitScreenState extends ConsumerState<NewRecoveryKitScreen> {
  final _password = TextEditingController();
  String? _error;
  var _busy = false;

  /// The new key, shown until the user leaves. Only in memory.
  String? _displayKey;
  DateTime? _created;

  @override
  void dispose() {
    _password.clear();
    _password.dispose();
    _displayKey = null;
    super.dispose();
  }

  Future<void> _create() async {
    if (_password.text.isEmpty || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final key = await ref
          .read(vaultControllerProvider.notifier)
          .createNewRecoveryKey(currentPassword: _password.text);
      final display = key.toDisplayString();
      key.dispose();
      _password.clear();
      if (!mounted) return;
      setState(() {
        _busy = false;
        _displayKey = display;
        _created = DateTime.now();
      });
    } on WrongMasterPasswordException {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = 'That isn’t your master password';
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      showMessage(context, 'Could not create a new kit. Try again.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final key = _displayKey;
    if (key == null) return _confirmStep();
    return AuthLayout(
      footer: FilledButton(
        onPressed: () => goBack(context),
        child: const Text('Done'),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 8),
          const FlowTitle(
            title: 'Your new Recovery Kit',
            description:
                'Save or print it now and keep it somewhere safe, off this '
                'device. Your previous kit no longer works.',
          ),
          const SizedBox(height: 24),
          RecoveryKeyCard(
            displayKey: key,
            createdLabel: 'Created ${formatDate(_created!)} · keep private',
            onSavePdf: () => exportRecoveryKit(
              context,
              ref,
              displayKey: key,
              output: RecoveryKitOutput.pdf,
              created: _created,
            ),
            onPrint: () => exportRecoveryKit(
              context,
              ref,
              displayKey: key,
              output: RecoveryKitOutput.print,
              created: _created,
            ),
          ),
        ],
      ),
    );
  }

  Widget _confirmStep() => AuthLayout(
    footer: FilledButton(
      onPressed: _password.text.isEmpty || _busy ? null : _create,
      child: _busy
          ? const SizedBox.square(
              dimension: 22,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            )
          : const Text('Create new kit'),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Row(children: [BackSquareButton()]),
        const SizedBox(height: 28),
        const FlowTitle(
          title: 'New Recovery Kit',
          description:
              'Lost or never saved your Recovery Kit? Make a new one. It '
              'replaces the old kit, which stops working.',
        ),
        const SizedBox(height: 24),
        FormCard(
          children: [
            PasswordField(
              label: 'Master password',
              controller: _password,
              autofocus: true,
              enabled: !_busy,
              errorText: _error,
              onChanged: (_) => setState(() => _error = null),
              onSubmitted: (_) => _create(),
            ),
          ],
        ),
        const SizedBox(height: 20),
        const WarningBanner(
          message:
              'The new key is shown once. Save the PDF or print it on the '
              'next screen, or write it down.',
        ),
      ],
    ),
  );
}
