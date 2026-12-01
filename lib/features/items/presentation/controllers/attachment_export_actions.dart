import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:arken/core/security/auto_lock.dart';
import 'package:arken/core/widgets/toasts.dart';
import 'package:arken/features/auth/presentation/controllers/vault_controller.dart';
import 'package:arken/features/items/data/attachment_exporter.dart';
export 'package:arken/features/items/data/attachment_exporter.dart'
    show AttachmentExporter, shareCopyLifetime;
import 'package:arken/features/items/domain/attachment.dart';

/// The platform exporter. Overridden with a fake in tests.
final attachmentExporterProvider = Provider<AttachmentExporter>(
  (ref) => const PlatformAttachmentExporter(),
);

enum AttachmentExport { save, share }

/// Saves or shares a decrypted copy of [attachment] ([bytes] stay owned by
/// the caller). Warns first, since the copy leaves ARKEN's encryption, and
/// keeps the vault from locking while the system dialog is open.
Future<void> exportAttachment(
  BuildContext context,
  WidgetRef ref, {
  required Attachment attachment,
  required Uint8List bytes,
  required AttachmentExport how,
  Rect? origin,
}) async {
  final confirmed = await _warn(context, attachment, how);
  if (confirmed != true || !context.mounted) return;

  final exporter = ref.read(attachmentExporterProvider);
  final guard = ref.read(autoLockGuardProvider);
  try {
    final done = await guard.run(
      () => switch (how) {
        AttachmentExport.save => exporter.save(
          name: attachment.name,
          bytes: bytes,
        ),
        AttachmentExport.share => exporter.share(
          name: attachment.name,
          mimeType: attachment.mimeType,
          bytes: bytes,
          origin: origin,
        ),
      },
    );
    if (how == AttachmentExport.share) _scheduleSweep(ref, exporter);
    if (done && context.mounted && how == AttachmentExport.save) {
      showSuccessToast(context, 'Copy saved');
    }
  } catch (_) {
    if (how == AttachmentExport.share) _scheduleSweep(ref, exporter);
    if (context.mounted) {
      showMessage(
        context,
        how == AttachmentExport.save
            ? 'Could not save the file.'
            : 'Could not share the file.',
      );
    }
  }
}

/// Also removes old share copies when the vault locks (the exporter's own
/// timer and the start-up sweep catch the rest).
void _scheduleSweep(WidgetRef ref, AttachmentExporter exporter) {
  ref
      .read(vaultControllerProvider.notifier)
      .onSessionEnd(
        () => unawaited(exporter.sweep(olderThan: shareCopyLifetime)),
      );
}

Future<bool?> _warn(
  BuildContext context,
  Attachment attachment,
  AttachmentExport how,
) => showDialog<bool>(
  context: context,
  builder: (context) => AlertDialog(
    title: Text(
      how == AttachmentExport.save ? 'Save a copy?' : 'Share this file?',
    ),
    content: Text(
      how == AttachmentExport.save
          ? '“${attachment.name}” will be saved unencrypted where you '
                'choose. Anyone with access to that place can open it.'
          : '“${attachment.name}” will be sent unencrypted to the app you '
                'pick. ARKEN can’t protect it after that.',
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context, false),
        child: const Text('Cancel'),
      ),
      TextButton(
        onPressed: () => Navigator.pop(context, true),
        child: Text(how == AttachmentExport.save ? 'Save copy' : 'Share'),
      ),
    ],
  ),
);
