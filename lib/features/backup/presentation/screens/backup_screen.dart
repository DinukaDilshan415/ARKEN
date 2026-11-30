import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:arken/core/router/app_routes.dart';
import 'package:arken/core/security/auto_lock.dart';
import 'package:arken/core/utils/date_format.dart';
import 'package:arken/core/widgets/page_header.dart';
import 'package:arken/core/widgets/toasts.dart';
import 'package:arken/features/auth/domain/password_strength.dart';
import 'package:arken/features/auth/presentation/widgets/warning_banner.dart';
import 'package:arken/features/backup/data/backup_service.dart';
import 'package:arken/features/backup/domain/backup_models.dart';
import 'package:arken/features/backup/presentation/controllers/backup_stats.dart';
import 'package:arken/features/backup/presentation/widgets/backup_widgets.dart';
import 'package:arken/features/items/domain/attachment.dart';
import 'package:arken/features/items/presentation/controllers/items_controller.dart';
import 'package:arken/features/settings/presentation/controllers/settings_controller.dart';
import 'package:arken/core/theme/arken_status_colors.dart';

/// "Backup & restore": last backup, what a backup contains, which password
/// protects it, and the export / restore actions.
class BackupScreen extends ConsumerStatefulWidget {
  const BackupScreen({super.key});

  @override
  ConsumerState<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends ConsumerState<BackupScreen> {
  var _kind = BackupPasswordKind.separate;
  final _master = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  String? _masterError;
  String? _passwordError;
  double? _progress; // non-null while exporting

  @override
  void dispose() {
    for (final c in [_master, _password, _confirm]) {
      c.clear();
      c.dispose();
    }
    super.dispose();
  }

  bool _validate() {
    String? masterError;
    String? passwordError;
    if (_kind == BackupPasswordKind.master) {
      if (_master.text.isEmpty) masterError = 'Enter your master password';
    } else {
      final checks = PasswordRequirements.check(_password.text, _confirm.text);
      if (!checks.longEnough) {
        passwordError =
            'Use at least ${PasswordRequirements.minLength} characters';
      } else if (!checks.matches) {
        passwordError = 'Passwords don’t match';
      } else if (!checks.isAcceptable) {
        passwordError = 'Choose a stronger password';
      }
    }
    setState(() {
      _masterError = masterError;
      _passwordError = passwordError;
    });
    return masterError == null && passwordError == null;
  }

  Future<void> _export() async {
    if (_progress != null || !_validate()) return;
    setState(() => _progress = 0);
    final password = _kind == BackupPasswordKind.master
        ? _master.text
        : _password.text;
    try {
      // File dialogs may background the app; don't auto-lock for that.
      final result = await ref
          .read(autoLockGuardProvider)
          .run(
            () => ref
                .read(backupServiceProvider)
                .export(
                  kind: _kind,
                  password: password,
                  destination: ref.read(backupDestinationProvider),
                  onProgress: (p) {
                    if (mounted) setState(() => _progress = p);
                  },
                ),
          );
      if (!mounted || result == null) return;
      for (final c in [_master, _password, _confirm]) {
        c.clear();
      }
      showSuccessToast(
        context,
        'Backup saved · ${result.fileName} (${formatBytes(result.bytes)})',
      );
    } on WrongMasterPasswordException {
      if (mounted) setState(() => _masterError = 'Incorrect master password');
    } catch (_) {
      if (mounted) showMessage(context, 'The backup could not be created.');
    } finally {
      if (mounted) setState(() => _progress = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final busy = _progress != null;
    return Scaffold(
      body: PageBody(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                children: [
                  Row(
                    children: [
                      const BackSquareButton(),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Text(
                          'Backup & restore',
                          style: theme.textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  const _LastBackupCard(),
                  const SectionTitle('Protect this backup with'),
                  RadioGroup<BackupPasswordKind>(
                    groupValue: _kind,
                    onChanged: (k) {
                      if (k != null && !busy) setState(() => _kind = k);
                    },
                    child: Column(
                      children: [
                        OptionCard(
                          value: BackupPasswordKind.master,
                          selected: _kind == BackupPasswordKind.master,
                          title: 'My master password',
                          onSelected: (k) => setState(() => _kind = k),
                          child: SecretInput(
                            controller: _master,
                            hint: 'Confirm your master password',
                            errorText: _masterError,
                            enabled: !busy,
                            onSubmitted: (_) => _export(),
                          ),
                        ),
                        const SizedBox(height: 14),
                        OptionCard(
                          value: BackupPasswordKind.separate,
                          selected: _kind == BackupPasswordKind.separate,
                          title: 'A separate backup password',
                          onSelected: (k) => setState(() => _kind = k),
                          child: Column(
                            children: [
                              SecretInput(
                                controller: _password,
                                hint: 'Backup password',
                                enabled: !busy,
                              ),
                              const SizedBox(height: 12),
                              SecretInput(
                                controller: _confirm,
                                hint: 'Confirm backup password',
                                errorText: _passwordError,
                                enabled: !busy,
                                onSubmitted: (_) => _export(),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  WarningBanner(
                    message: _kind == BackupPasswordKind.separate
                        ? 'If you forget this password, nobody can open the '
                              'backup — not even ARKEN.'
                        : 'Anyone with this file and your master password can '
                              'open it. Keep it somewhere safe.',
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FilledButton.icon(
                    onPressed: busy ? null : _export,
                    icon: busy
                        ? const SizedBox.square(
                            dimension: 20,
                            child: CircularProgressIndicator(strokeWidth: 2.5),
                          )
                        : const Icon(Icons.download_rounded),
                    label: Text(
                      busy
                          ? 'Encrypting… ${(_progress! * 100).round()}%'
                          : 'Create encrypted backup',
                    ),
                  ),
                  const SizedBox(height: 14),
                  OutlinedButton.icon(
                    onPressed: busy
                        ? null
                        : () => context.push(AppRoutes.restore),
                    icon: Icon(
                      Icons.upload_rounded,
                      color: context.colors.secondary,
                    ),
                    label: const Text('Restore from a .arken file'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LastBackupCard extends ConsumerWidget {
  const _LastBackupCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final last = ref.watch(
      settingsControllerProvider.select((s) => s.lastBackupAt),
    );
    final now = ref.watch(clockProvider)();
    final stats = ref.watch(backupStatsProvider).value;

    final brand = context.brand;
    return BackupCard(
      color: brand.hero,
      borderColor: brand.hero,
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Last backup',
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: brand.heroMuted,
                  ),
                ),
              ),
              if (last == null)
                StatusBadge(
                  text: 'Never',
                  color: brand.heroHighlight,
                  background: brand.heroTile,
                )
              else if (now.difference(last).inDays >= 7)
                StatusBadge(
                  text: formatDaysAgo(last, now),
                  color: brand.heroHighlight,
                  background: brand.heroTile,
                )
              else
                StatusBadge(
                  text: formatDaysAgo(last, now),
                  color: brand.heroAccent,
                  background: brand.heroTile,
                ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: StatTile(
                  value: '${stats?.items ?? '–'}',
                  label: 'items',
                  onHero: true,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: StatTile(
                  value: '${stats?.files ?? '–'}',
                  label: 'files',
                  onHero: true,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: StatTile(
                  value: stats == null ? '–' : formatBytes(stats.bytes),
                  label: 'size',
                  onHero: true,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text.rich(
            TextSpan(
              text: 'Saved as one encrypted ',
              children: [
                TextSpan(
                  text: '.arken',
                  style: TextStyle(
                    color: brand.heroAccent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const TextSpan(text: ' file you control.'),
              ],
            ),
            style: theme.textTheme.bodyMedium?.copyWith(color: brand.heroMuted),
          ),
        ],
      ),
    );
  }
}
