import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:arken/features/auth/presentation/controllers/vault_controller.dart';

import 'clipboard_service.dart';

/// The platform clipboard. Overridden with a fake in tests.
final clipboardWriterProvider = Provider<ClipboardWriter>(
  (ref) => const SystemClipboardWriter(),
);

/// App-wide clipboard with 30 s auto-clear. Also clears the moment the
/// vault locks.
final clipboardServiceProvider = Provider<ClipboardService>((ref) {
  final service = ClipboardService(ref.watch(clipboardWriterProvider));
  ref.listen(vaultControllerProvider.select((s) => s.isUnlocked), (_, open) {
    if (!open) service.clearNow();
  });
  ref.onDispose(service.dispose);
  return service;
});
