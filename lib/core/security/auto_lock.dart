import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:arken/features/auth/presentation/controllers/vault_controller.dart';
import 'package:arken/features/settings/presentation/controllers/settings_controller.dart';

/// Pauses "lock on background" while ARKEN itself sends the app to the
/// background, e.g. the system file picker or a biometric enrolment prompt.
/// Inactivity locking keeps running.
class AutoLockGuard {
  var _depth = 0;

  bool get isSuspended => _depth > 0;

  Future<T> run<T>(Future<T> Function() action) async {
    _depth++;
    try {
      return await action();
    } finally {
      _depth--;
    }
  }
}

final autoLockGuardProvider = Provider<AutoLockGuard>((ref) => AutoLockGuard());

/// Locks the vault after the configured idle time and, optionally, when the
/// app is hidden (backgrounded on mobile, minimised on desktop).
///
/// Any pointer or keyboard input resets the idle timer. Wraps the whole app
/// (see `ArkenApp`), so dialogs and sheets count as activity too.
class AutoLockScope extends ConsumerStatefulWidget {
  const AutoLockScope({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<AutoLockScope> createState() => _AutoLockScopeState();
}

class _AutoLockScopeState extends ConsumerState<AutoLockScope>
    with WidgetsBindingObserver {
  Timer? _idle;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    HardwareKeyboard.instance.addHandler(_onKey);
    _restart();
  }

  @override
  void dispose() {
    _idle?.cancel();
    HardwareKeyboard.instance.removeHandler(_onKey);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  bool _onKey(KeyEvent event) {
    _restart();
    return false; // never consume the key
  }

  /// (Re)starts the idle timer, or stops it when locked / set to "never".
  void _restart() {
    _idle?.cancel();
    _idle = null;
    if (!ref.read(vaultControllerProvider).isUnlocked) return;
    final delay = ref.read(settingsControllerProvider).autoLockDelay.duration;
    if (delay == null) return;
    _idle = Timer(delay, _lock);
  }

  void _lock() {
    _idle?.cancel();
    _idle = null;
    ref.read(vaultControllerProvider.notifier).lock();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final leaving =
        state == AppLifecycleState.hidden || state == AppLifecycleState.paused;
    if (!leaving) return;
    if (!ref.read(settingsControllerProvider).lockOnBackground) return;
    if (ref.read(autoLockGuardProvider).isSuspended) return;
    if (ref.read(vaultControllerProvider).isUnlocked) _lock();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(
      vaultControllerProvider.select((s) => s.sessionId),
      (_, _) => _restart(),
    );
    ref.listen(
      settingsControllerProvider.select((s) => s.autoLockDelay),
      (_, _) => _restart(),
    );
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _restart(),
      onPointerSignal: (_) => _restart(), // mouse wheel, trackpad
      child: widget.child,
    );
  }
}
