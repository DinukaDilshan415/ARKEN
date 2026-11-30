import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:arken/core/database/database_provider.dart';
import 'package:arken/core/router/app_routes.dart';
import 'package:arken/core/theme/arken_status_colors.dart';
import 'package:arken/core/theme/arken_theme.dart';
import 'package:arken/core/widgets/arrow_label.dart';
import 'package:arken/core/widgets/auth_layout.dart';
import 'package:arken/core/widgets/form_card.dart';
import 'package:arken/core/widgets/toasts.dart';
import 'package:arken/features/auth/domain/password_strength.dart';
import 'package:arken/features/auth/presentation/controllers/vault_controller.dart';
import 'package:arken/features/auth/presentation/widgets/erase_vault_dialog.dart';
import 'package:arken/features/auth/presentation/widgets/flow_title.dart';
import 'package:arken/features/auth/presentation/widgets/new_password_form.dart';
import 'package:arken/features/settings/presentation/controllers/settings_controller.dart';

/// "Forgot master password": step 1 checks the recovery key from the
/// Recovery Kit, step 2 sets a new master password (the vault key and all
/// items stay the same). If the kit is lost too, the vault can only be
/// erased and started over.
class RecoverScreen extends ConsumerStatefulWidget {
  const RecoverScreen({super.key});

  @override
  ConsumerState<RecoverScreen> createState() => _RecoverScreenState();
}

class _RecoverScreenState extends ConsumerState<RecoverScreen> {
  final _key = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  var _keyVerified = false;
  var _busy = false;
  String? _keyError;

  @override
  void dispose() {
    for (final c in [_key, _password, _confirm]) {
      c.clear();
      c.dispose();
    }
    super.dispose();
  }

  void _verifyKey() {
    if (_busy) return;
    try {
      ref.read(vaultControllerProvider.notifier).verifyRecoveryKey(_key.text);
      setState(() {
        _keyVerified = true;
        _keyError = null;
      });
    } on InvalidRecoveryKeyException catch (e) {
      setState(
        () => _keyError = e.malformed
            ? 'That isn’t a complete recovery key. It has 13 groups of 4 '
                  'letters and numbers.'
            : 'This recovery key doesn’t open this vault.',
      );
    }
  }

  Future<void> _reset() async {
    final checks = PasswordRequirements.check(_password.text, _confirm.text);
    if (!checks.isAcceptable || _busy) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(vaultControllerProvider.notifier)
          .recoverWithRecoveryKey(
            recoveryKey: _key.text,
            newPassword: _password.text,
          );
      if (!mounted) return;
      showSuccessToast(context, 'Master password changed');
      context.go(AppRoutes.dashboard);
    } on InvalidRecoveryKeyException {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _keyVerified = false;
        _keyError = 'This recovery key doesn’t open this vault.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      showMessage(context, 'Could not change the password. Try again.');
    }
  }

  Future<void> _erase() async {
    if (!await confirmEraseVault(context) || !mounted) return;
    await ref.read(vaultEraserProvider)();
    ref.invalidate(settingsControllerProvider);
    if (!mounted) return;
    showSuccessToast(context, 'Vault erased. Create a new one to start over.');
    context.go(AppRoutes.createPassword);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final checks = PasswordRequirements.check(_password.text, _confirm.text);
    return AuthLayout(
      footer: FilledButton(
        onPressed: _busy
            ? null
            : _keyVerified
            ? (checks.isAcceptable ? _reset : null)
            : (_key.text.trim().isEmpty ? null : _verifyKey),
        child: _busy
            ? const SizedBox.square(
                dimension: 22,
                child: CircularProgressIndicator(strokeWidth: 2.5),
              )
            : ArrowLabel(_keyVerified ? 'Set new password' : 'Continue'),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconButton.filled(
                tooltip: 'Back',
                onPressed: _busy
                    ? null
                    : () => _keyVerified
                          ? setState(() => _keyVerified = false)
                          : context.go(AppRoutes.unlock),
                style: IconButton.styleFrom(
                  backgroundColor: context.colors.surfaceContainer,
                  foregroundColor: context.colors.onSurface,
                  fixedSize: const Size(52, 52),
                  shape: RoundedRectangleBorder(
                    borderRadius: context.shapes.iconButton(52),
                    side: BorderSide(color: context.colors.outlineVariant),
                  ),
                ),
                icon: const Icon(Icons.chevron_left_rounded),
              ),
            ],
          ),
          const SizedBox(height: 28),
          if (!_keyVerified) ...[
            const FlowTitle(
              title: 'Recover vault',
              description:
                  'Forgot your master password? Type the recovery key from '
                  'your Recovery Kit. Your items stay exactly as they are.',
            ),
            const SizedBox(height: 24),
            FormCard(
              children: [
                const FieldLabel('Recovery key'),
                TextField(
                  key: const ValueKey('recovery-key'),
                  controller: _key,
                  autofocus: true,
                  autocorrect: false,
                  enableSuggestions: false,
                  enableIMEPersonalizedLearning: false,
                  keyboardType: TextInputType.visiblePassword,
                  textCapitalization: TextCapitalization.characters,
                  minLines: 2,
                  maxLines: 4,
                  inputFormatters: [LengthLimitingTextInputFormatter(80)],
                  style: theme.textTheme.titleMedium?.merge(ArkenTheme.mono),
                  onChanged: (_) => setState(() => _keyError = null),
                  onSubmitted: (_) => _verifyKey(),
                  decoration: InputDecoration(
                    hintText: 'XXXX-XXXX-XXXX-…',
                    errorText: _keyError,
                    errorMaxLines: 3,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Dashes and spaces don’t matter.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: context.colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 28),
            _LostKit(onErase: _busy ? null : _erase),
          ] else ...[
            const FlowTitle(
              title: 'Choose a new master password',
              description:
                  'Recovery key accepted. Pick a new master password; your '
                  'Recovery Kit keeps working.',
            ),
            const SizedBox(height: 24),
            NewPasswordForm(
              password: _password,
              confirm: _confirm,
              enabled: !_busy,
              label: 'New master password',
              onChanged: () => setState(() {}),
              onSubmitted: _reset,
            ),
          ],
        ],
      ),
    );
  }
}

/// "Lost your Recovery Kit too?" — the only way out is to start over.
class _LostKit extends StatelessWidget {
  const _LostKit({required this.onErase});

  final VoidCallback? onErase;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
      decoration: BoxDecoration(
        color: c.surfaceContainer,
        borderRadius: BorderRadius.circular(context.shapes.cardRadius + 4),
        border: Border.all(color: c.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Lost your Recovery Kit too?',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Your vault is encrypted with your master password, and only '
            'the recovery key can stand in for it. Without either, nobody '
            '— not even ARKEN — can open it. You can erase it and start a '
            'new vault, then restore a .arken backup if you have one.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: c.onSurfaceVariant,
              height: 1.45,
            ),
          ),
          TextButton.icon(
            style: TextButton.styleFrom(
              foregroundColor: c.error,
              padding: const EdgeInsets.symmetric(vertical: 8),
            ),
            onPressed: onErase,
            icon: const Icon(Icons.delete_forever_outlined),
            label: const Text('Erase vault and start over'),
          ),
        ],
      ),
    );
  }
}
