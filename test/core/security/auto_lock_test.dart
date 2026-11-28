import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:arken/core/security/auto_lock.dart';
import 'package:arken/core/security/clipboard_provider.dart';
import 'package:arken/features/auth/presentation/controllers/vault_controller.dart';
import 'package:arken/features/settings/domain/app_settings.dart';
import 'package:arken/features/settings/presentation/controllers/settings_controller.dart';

import '../../helpers/pump_app.dart';
import '../../helpers/test_env.dart';

void main() {
  late TestEnv env;
  late ProviderContainer container;

  setUp(() async {
    env = await TestEnv.create();
    container = await env.unlockedWith([]);
  });
  tearDown(() => env.dispose());

  bool unlocked() => container.read(vaultControllerProvider).isUnlocked;

  Future<void> start(
    WidgetTester tester, {
    AutoLockDelay delay = AutoLockDelay.oneMinute,
    bool lockOnBackground = true,
  }) async {
    await tester.runAsync(() async {
      final s = container.read(settingsControllerProvider.notifier);
      await s.setAutoLockDelay(delay);
      await s.setLockOnBackground(enabled: lockOnBackground);
    });
    await pumpArkenApp(tester, env, container: container);
    await pumpUntilFound(tester, find.text('Categories'));
  }

  Future<void> background(WidgetTester tester) async {
    final binding = tester.binding;
    binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    await tester.pump();
  }

  Future<void> foreground(WidgetTester tester) async {
    final binding = tester.binding;
    final state = binding.lifecycleState;
    if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused) {
      binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    }
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
  }

  group('inactivity', () {
    testWidgets('locks after the configured idle time', (tester) async {
      await start(tester);
      await tester.pump(const Duration(seconds: 50));
      expect(unlocked(), isTrue);
      await tester.pump(const Duration(seconds: 15));
      expect(unlocked(), isFalse);
      await pumpUntilFound(tester, find.text('Unlock Vault'));
    });

    testWidgets('taps reset the timer', (tester) async {
      await start(tester);
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(seconds: 45));
        await tester.tapAt(const Offset(200, 600));
      }
      expect(unlocked(), isTrue); // 3 minutes, never idle for 1
      await tester.pump(const Duration(seconds: 61));
      expect(unlocked(), isFalse);
    });

    testWidgets('key presses reset the timer', (tester) async {
      await start(tester);
      await tester.pump(const Duration(seconds: 45));
      await tester.sendKeyEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pump(const Duration(seconds: 45));
      expect(unlocked(), isTrue);
      await tester.pump(const Duration(seconds: 20));
      expect(unlocked(), isFalse);
    });

    testWidgets('"Never" does not lock', (tester) async {
      await start(tester, delay: AutoLockDelay.never);
      await tester.pump(const Duration(hours: 3));
      expect(unlocked(), isTrue);
    });

    testWidgets('changing the delay takes effect immediately', (tester) async {
      await start(tester, delay: AutoLockDelay.oneHour);
      await tester.pump(const Duration(minutes: 30));
      // In the fake-time zone, so the restarted timer uses fake time.
      unawaited(
        container
            .read(settingsControllerProvider.notifier)
            .setAutoLockDelay(AutoLockDelay.oneMinute),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 61));
      expect(unlocked(), isFalse);
    });
  });

  group('background', () {
    testWidgets('locks when the app is hidden', (tester) async {
      await start(tester);
      await background(tester);
      expect(unlocked(), isFalse);
      await foreground(tester);
      await pumpUntilFound(tester, find.text('Unlock Vault'));
    });

    testWidgets('only switching focus (inactive) does not lock', (
      tester,
    ) async {
      await start(tester);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
      expect(unlocked(), isTrue);
      await foreground(tester);
    });

    testWidgets('can be turned off', (tester) async {
      await start(tester, lockOnBackground: false);
      await background(tester);
      expect(unlocked(), isTrue);
      await foreground(tester);
    });

    testWidgets('suspended while ARKEN itself opens a system picker', (
      tester,
    ) async {
      await start(tester);
      final guard = container.read(autoLockGuardProvider);
      final done = Completer<void>();
      final picking = guard.run(() => done.future);
      await background(tester);
      expect(unlocked(), isTrue);
      await foreground(tester);
      done.complete();
      await tester.runAsync(() => picking);
      expect(guard.isSuspended, isFalse);

      await background(tester);
      expect(unlocked(), isFalse);
      await foreground(tester);
    });
  });

  testWidgets('locking by timeout also clears a copied value', (tester) async {
    await start(tester);
    await tester.runAsync(
      () => container.read(clipboardServiceProvider).copy('secret'),
    );
    expect(env.clipboard.current, 'secret');
    await tester.pump(const Duration(seconds: 61));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    expect(env.clipboard.current, '');
  });
}
