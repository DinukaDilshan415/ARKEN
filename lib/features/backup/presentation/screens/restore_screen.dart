import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import 'package:arken/core/router/app_routes.dart';
import 'package:arken/core/security/auto_lock.dart';
import 'package:arken/core/utils/date_format.dart';
import 'package:arken/core/widgets/page_header.dart';
import 'package:arken/core/widgets/password_field.dart';
import 'package:arken/core/widgets/toasts.dart';
import 'package:arken/features/backup/data/backup_format.dart';
import 'package:arken/features/backup/data/backup_service.dart';
import 'package:arken/features/backup/domain/backup_models.dart';
import 'package:arken/features/backup/presentation/controllers/backup_stats.dart';
import 'package:arken/features/backup/presentation/widgets/backup_widgets.dart';
import 'package:arken/features/items/domain/attachment.dart';
import 'package:arken/core/theme/arken_status_colors.dart';

/// Restore flow: choose file → header check → password → verify (preview)
/// → Merge or Replace → restore.
class RestoreScreen extends ConsumerStatefulWidget {
  const RestoreScreen({super.key});

  @override
  ConsumerState<RestoreScreen> createState() => _RestoreScreenState();
}

class _RestoreScreenState extends ConsumerState<RestoreScreen> {
  final _password = TextEditingController();
  File? _file;
  BackupHeader? _header;
  String? _fileError;
  String? _passwordError;
  String? _damaged;
  VerifiedBackup? _verified;
  var _mode = RestoreMode.merge;
  var _busy = false;
  double? _progress;

  @override
  void dispose() {
    _verified?.dispose();
    _password.clear();
    _password.dispose();
    super.dispose();
  }

  void _resetVerification() {
    _verified?.dispose();
    _verified = null;
    _damaged = null;
  }

  Future<void> _pickFile() async {
    final picker = ref.read(backupFilePickerProvider);
    final file = await ref.read(autoLockGuardProvider).run(picker.pick);
    if (file == null || !mounted) return;
    setState(() {
      _resetVerification();
      _file = file;
      _header = null;
      _fileError = null;
      _passwordError = null;
    });
    try {
      final header = await BackupHeader.read(file);
      if (mounted) setState(() => _header = header);
    } on BackupFormatException catch (e) {
      if (mounted) setState(() => _fileError = e.message);
    } on FileSystemException {
      if (mounted) setState(() => _fileError = 'The file could not be read');
    }
  }

  Future<void> _verify() async {
    final file = _file;
    if (file == null || _header == null || _busy) return;
    if (_password.text.isEmpty) {
      setState(() => _passwordError = 'Enter the backup password');
      return;
    }
    setState(() {
      _busy = true;
      _passwordError = null;
      _resetVerification();
    });
    try {
      final verified = await ref
          .read(backupServiceProvider)
          .verify(file, _password.text);
      if (!mounted) {
        verified.dispose();
        return;
      }
      _password.clear();
      setState(() => _verified = verified);
    } on BackupWrongPasswordException {
      if (mounted) setState(() => _passwordError = 'Wrong password');
    } on BackupCorruptException {
      if (mounted) {
        setState(
          () => _damaged =
              'This backup is damaged or incomplete. '
              'Nothing was changed.',
        );
      }
    } on BackupFormatException catch (e) {
      if (mounted) setState(() => _fileError = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restore() async {
    final verified = _verified;
    if (verified == null || _busy) return;
    if (_mode == RestoreMode.replace) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Replace everything?'),
          content: const Text(
            'Everything currently in this vault will be erased and replaced '
            'by the backup. This can’t be undone.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              style: TextButton.styleFrom(
                foregroundColor: context.colors.error,
              ),
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Replace'),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    }
    setState(() {
      _busy = true;
      _progress = 0;
    });
    try {
      final result = await ref
          .read(backupServiceProvider)
          .restore(
            verified,
            _mode,
            onProgress: (p) {
              if (mounted) setState(() => _progress = p);
            },
          );
      await ref.read(backupFilePickerProvider).cleanup();
      if (!mounted) return;
      final restored = result.itemsAdded + result.itemsUpdated;
      showSuccessToast(
        context,
        'Restored $restored ${restored == 1 ? 'item' : 'items'}',
      );
      context.go(AppRoutes.dashboard);
    } on BackupCorruptException {
      if (mounted) {
        setState(() {
          _resetVerification();
          _damaged =
              'This backup is damaged or incomplete. Nothing was '
              'changed.';
        });
      }
    } catch (_) {
      if (mounted) {
        showMessage(context, 'Restore failed. Your vault was not changed.');
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _progress = null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final verified = _verified;
    final header = _header;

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
                          'Restore backup',
                          style: theme.textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  _FileCard(
                    file: _file,
                    error: _fileError,
                    onChoose: _busy ? null : _pickFile,
                  ),
                  if (header != null) ...[
                    const SizedBox(height: 22),
                    PasswordField(
                      label: header.passwordKind == BackupPasswordKind.master
                          ? 'Master password used for this backup'
                          : 'Backup password',
                      controller: _password,
                      showVisibilityToggle: true,
                      enabled: !_busy,
                      errorText: _passwordError,
                      onChanged: (_) {
                        if (_verified != null || _passwordError != null) {
                          setState(() {
                            _resetVerification();
                            _passwordError = null;
                          });
                        }
                      },
                      onSubmitted: (_) => _verify(),
                    ),
                    if (verified == null) ...[
                      const SizedBox(height: 14),
                      OutlinedButton(
                        onPressed: _busy ? null : _verify,
                        child: _busy
                            ? const SizedBox.square(
                                dimension: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                ),
                              )
                            : const Text('Verify backup'),
                      ),
                    ],
                  ],
                  if (_damaged != null) ...[
                    const SizedBox(height: 18),
                    BackupCard(
                      color: context.colors.errorContainer,
                      borderColor: context.colors.error.withValues(alpha: 0.4),
                      child: Text(
                        _damaged!,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: context.colors.error,
                        ),
                      ),
                    ),
                  ],
                  if (verified != null) ...[
                    const SizedBox(height: 18),
                    _VerifiedCard(preview: verified.preview),
                    const SectionTitle('How should we restore it?'),
                    RadioGroup<RestoreMode>(
                      groupValue: _mode,
                      onChanged: (m) {
                        if (m != null && !_busy) setState(() => _mode = m);
                      },
                      child: Column(
                        children: [
                          OptionCard(
                            value: RestoreMode.merge,
                            selected: _mode == RestoreMode.merge,
                            title: 'Merge with this vault',
                            description:
                                'Adds missing items. If an item exists in '
                                'both, the newest version is kept.',
                            onSelected: (m) => setState(() => _mode = m),
                          ),
                          const SizedBox(height: 14),
                          OptionCard(
                            value: RestoreMode.replace,
                            selected: _mode == RestoreMode.replace,
                            title: 'Replace everything',
                            description:
                                'Erases this vault and restores the backup '
                                'exactly. Best for a new phone.',
                            onSelected: (m) => setState(() => _mode = m),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (verified != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: FilledButton(
                  onPressed: _busy ? null : _restore,
                  child: Text(
                    _progress != null
                        ? 'Restoring… ${(_progress! * 100).round()}%'
                        : 'Restore ${verified.preview.itemCount} '
                              '${verified.preview.itemCount == 1 ? 'item' : 'items'}',
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _FileCard extends StatelessWidget {
  const _FileCard({
    required this.file,
    required this.error,
    required this.onChoose,
  });

  final File? file;
  final String? error;
  final VoidCallback? onChoose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final f = file;
    final mobile = Platform.isAndroid || Platform.isIOS;
    final details = f == null
        ? 'Choose a .arken file to restore'
        : [
            if (f.existsSync()) formatBytes(f.lengthSync()),
            // On phones the picker hands us a private copy; its folder name
            // means nothing to the user.
            if (!mobile) 'from ${p.basename(f.parent.path)}',
          ].join(' · ');

    return BackupCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      borderColor: error != null ? context.colors.error : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: context.brand.hero,
                  borderRadius: context.shapes.card,
                ),
                child: Icon(
                  Icons.lock_outline_rounded,
                  color: context.brand.heroHighlight,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      f == null ? 'No file selected' : p.basename(f.path),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      details,
                      maxLines: 2,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: context.colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton(
                onPressed: onChoose,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 44),
                  backgroundColor: context.colors.secondary.withValues(
                    alpha: 0.12,
                  ),
                  foregroundColor: context.colors.secondary,
                  side: BorderSide.none,
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  shape: const StadiumBorder(),
                  textStyle: const TextStyle(fontWeight: FontWeight.w700),
                ),
                child: Text(f == null ? 'Choose' : 'Change'),
              ),
            ],
          ),
          if (error != null) ...[
            const SizedBox(height: 12),
            Text(
              error!,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: context.colors.error,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _VerifiedCard extends StatelessWidget {
  const _VerifiedCard({required this.preview});
  final BackupPreview preview;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    String plural(int n, String word) => '$n $word${n == 1 ? '' : 's'}';
    final parts = [
      plural(preview.itemCount, 'item'),
      plural(preview.attachmentCount, 'document'),
      if (preview.categoryCount == 1)
        '1 category'
      else
        '${preview.categoryCount} categories',
    ];
    return BackupCard(
      color: context.status.successContainer,
      borderColor: context.status.successBorder,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.verified_user_outlined, color: context.status.success),
              const SizedBox(width: 14),
              Flexible(
                child: Text(
                  'Backup verified',
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: context.status.success,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(parts.join(' · '), style: theme.textTheme.bodyLarge),
          const SizedBox(height: 4),
          Text(
            'Created ${formatDateTime(preview.createdAt)} on '
            '${platformLabel(preview.platform)}',
            style: theme.textTheme.bodyLarge,
          ),
        ],
      ),
    );
  }
}
