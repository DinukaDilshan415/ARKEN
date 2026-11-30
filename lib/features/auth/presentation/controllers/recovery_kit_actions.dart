import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:arken/core/security/auto_lock.dart';
import 'package:arken/core/utils/date_format.dart';
import 'package:arken/core/widgets/toasts.dart';
import 'package:arken/features/auth/data/recovery_kit_document.dart';

/// Saves or prints the Recovery Kit PDF. Overridden with a fake in tests.
final recoveryKitExporterProvider = Provider<RecoveryKitExporter>(
  (ref) => const PlatformRecoveryKitExporter(),
);

enum RecoveryKitOutput { pdf, print }

/// Builds the kit PDF in memory and saves it where the user chooses, or
/// prints it. Saving asks first: the file holds the key in readable form.
/// Returns true once the kit was saved or sent to the printer.
Future<bool> exportRecoveryKit(
  BuildContext context,
  WidgetRef ref, {
  required String displayKey,
  required RecoveryKitOutput output,
  DateTime? created,
}) async {
  if (output == RecoveryKitOutput.pdf) {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Save Recovery Kit as PDF?'),
        content: const Text(
          'The PDF contains your recovery key in readable form. Anyone who '
          'gets the file can use it with your device to open your vault.\n\n'
          'Best: print it and delete the file. Never keep it on this phone '
          'or in cloud storage.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Save PDF'),
          ),
        ],
      ),
    );
    if (ok != true) return false;
  }

  final pdf = await RecoveryKitDocument.build(
    displayKey: displayKey,
    created: formatDate(created ?? DateTime.now()),
  );
  final exporter = ref.read(recoveryKitExporterProvider);
  try {
    // System dialogs send the app to the background on phones; that
    // must not trigger "lock when leaving the app".
    final done = await ref
        .read(autoLockGuardProvider)
        .run(
          () => output == RecoveryKitOutput.pdf
              ? exporter.save(pdf)
              : exporter.print(pdf),
        );
    if (done && context.mounted) {
      showSuccessToast(
        context,
        output == RecoveryKitOutput.pdf
            ? 'Recovery Kit saved'
            : 'Recovery Kit sent to the printer',
      );
    }
    return done;
  } on Exception {
    if (context.mounted) {
      showMessage(
        context,
        output == RecoveryKitOutput.pdf
            ? 'Could not save the PDF. Write the key down instead.'
            : 'Printing is not available. Save the PDF or write the key '
                  'down instead.',
      );
    }
    return false;
  } finally {
    pdf.fillRange(0, pdf.length, 0);
  }
}
