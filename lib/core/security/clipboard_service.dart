import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';

/// Writes to the system clipboard. Swappable for tests.
abstract interface class ClipboardWriter {
  Future<void> write(String text);
  Future<void> clear();
}

/// Flutter's clipboard everywhere, except Android where a small platform
/// channel (see `MainActivity.kt`) marks copies as sensitive, so Android 13+
/// hides them from the clipboard preview and keyboard suggestions, and
/// clears with `clearPrimaryClip()`.
class SystemClipboardWriter implements ClipboardWriter {
  const SystemClipboardWriter();

  static const _channel = MethodChannel('arken/clipboard');

  @override
  Future<void> write(String text) async {
    if (Platform.isAndroid) {
      await _channel.invokeMethod<void>('copySensitive', {'text': text});
    } else {
      await Clipboard.setData(ClipboardData(text: text));
    }
  }

  @override
  Future<void> clear() async {
    if (Platform.isAndroid) {
      await _channel.invokeMethod<void>('clear');
    } else {
      await Clipboard.setData(const ClipboardData(text: ''));
    }
  }
}

/// Copies values and clears the clipboard [clearAfter] later (30 s), or
/// immediately via [clearNow] (e.g. on lock).
///
/// The clipboard is cleared unconditionally rather than "only if it still
/// holds our value": reading it back shows a "pasted from clipboard" notice
/// on Android 12+ and is blocked in the background.
class ClipboardService {
  ClipboardService(
    this._writer, {
    this.clearAfter = const Duration(seconds: 30),
  });

  final ClipboardWriter _writer;
  final Duration clearAfter;
  Timer? _timer;

  /// Whether a copied value is waiting to be cleared.
  bool get hasPendingClear => _timer?.isActive ?? false;

  Future<void> copy(String text) async {
    _timer?.cancel();
    await _writer.write(text);
    _timer = Timer(clearAfter, () => unawaited(clearNow()));
  }

  Future<void> clearNow() async {
    final hadPending = _timer != null;
    _timer?.cancel();
    _timer = null;
    if (hadPending) await _writer.clear();
  }

  void dispose() {
    _timer?.cancel();
    _timer = null;
  }
}
