import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:arken/core/router/app_router.dart';
import 'package:arken/core/router/app_routes.dart';
import 'package:arken/core/widgets/auth_layout.dart';
import 'package:arken/features/auth/domain/vault_meta.dart';
import 'package:arken/features/auth/presentation/controllers/vault_controller.dart';
import 'package:arken/features/auth/presentation/controllers/vault_setup_controller.dart';

import '../../../../helpers/pump_app.dart';
import '../../../../helpers/test_env.dart';

const _password = 'Coffee at 7am, always!';
const _newPassword = 'Tea at 9pm, never late!';

void main() {
  late TestEnv env;
  tearDown(() => env.dispose());

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  group('forgot master password', () {
    late VaultMeta meta;
    late String recoveryKey;

    setUp(() async {
      env = await TestEnv.create();
      (meta, recoveryKey) = await env.createVault(_password);
    });

    testWidgets('Use Recovery Kit → new password → vault opens', (
      tester,
    ) async {
      await pumpArkenApp(tester, env, meta: meta);
      await tapVisible(tester, find.text('Use Recovery Kit'));
      await pumpUntilFound(tester, find.text('Recover vault'));

      // A typo is caught before anything changes.
      await tester.enterText(
        find.byKey(const ValueKey('recovery-key')),
        '7KQ4-M2XP',
      );
      await tester.pump();
      await tapVisible(tester, find.text('Continue'));
      expect(find.textContaining('isn’t a complete recovery key'), findsOne);

      await tester.enterText(
        find.byKey(const ValueKey('recovery-key')),
        recoveryKey,
      );
      await tester.pump();
      await tapVisible(tester, find.text('Continue'));
      await pumpUntilFound(tester, find.text('Choose a new master password'));

      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), _newPassword);
      await tester.enterText(fields.at(1), _newPassword);
      await tester.pump();
      await tapVisible(tester, find.text('Set new password'));
      await pumpUntilFound(tester, find.text('Categories'));
    });

    testWidgets('lost kit too: erase after typing ERASE', (tester) async {
      await pumpArkenApp(tester, env, meta: meta);
      await tapVisible(tester, find.text('Use Recovery Kit'));
      await pumpUntilFound(tester, find.text('Lost your Recovery Kit too?'));
      await tapVisible(tester, find.text('Erase vault and start over'));
      await tester.pumpAndSettle();
      expect(find.text('Erase this vault?'), findsOneWidget);

      final erase = find.widgetWithText(TextButton, 'Erase vault');
      expect(tester.widget<TextButton>(erase).onPressed, isNull);
      await tester.enterText(find.byType(TextField).last, 'erase');
      await tester.pump();
      await tester.tap(erase);
      await settle(tester);
      await pumpUntilFound(tester, find.text('Choose your master password'));
    });
  });

  group('Recovery Kit export', () {
    setUp(() async => env = await TestEnv.create());

    testWidgets('Save PDF warns first, then saves; Print prints', (
      tester,
    ) async {
      final c = env.container();
      await tester.runAsync(
        () => c.read(vaultSetupProvider.notifier).start(_password),
      );
      await pumpArkenApp(tester, env, container: c);
      c.read(appRouterProvider).go(AppRoutes.recoveryKit);
      await pumpUntilFound(tester, find.text('Your Recovery Kit'));

      await tapVisible(tester, find.text('Save PDF'));
      await tester.pumpAndSettle();
      expect(find.text('Save Recovery Kit as PDF?'), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, 'Save PDF'));
      await settle(tester);
      expect(env.kitExporter.saved, hasLength(1));
      expect(
        String.fromCharCodes(env.kitExporter.saved.single.take(5)),
        '%PDF-',
      );
      await pumpUntilFound(tester, find.text('Recovery Kit saved'));

      await tapVisible(tester, find.text('Print'));
      await settle(tester);
      expect(env.kitExporter.printed, hasLength(1));
    });
  });

  group('Settings', () {
    late ProviderContainer container;

    setUp(() async {
      env = await TestEnv.create();
      container = await env.unlockedWith([], password: _password);
    });

    Future<void> openSettingsRoute(WidgetTester tester, String route) async {
      await pumpArkenApp(tester, env, container: container);
      await pumpUntilFound(tester, find.text('Categories'));
      container.read(appRouterProvider).go(AppRoutes.settings);
      await pumpUntilFound(tester, find.text('APPEARANCE'));
      unawaited(container.read(appRouterProvider).push(route));
    }

    testWidgets('settings list the vault actions', (tester) async {
      await pumpArkenApp(tester, env, container: container);
      await pumpUntilFound(tester, find.text('Categories'));
      container.read(appRouterProvider).go(AppRoutes.settings);
      await pumpUntilFound(tester, find.text('APPEARANCE'));
      await tester.scrollUntilVisible(
        find.text('Erase vault from this device'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Change master password'), findsOneWidget);
      expect(find.text('New Recovery Kit'), findsOneWidget);
    });

    testWidgets('change master password checks the current one', (
      tester,
    ) async {
      await openSettingsRoute(tester, AppRoutes.changePassword);
      await pumpUntilFound(tester, find.text('Change master password'));
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), 'wrong');
      await tester.enterText(fields.at(1), _newPassword);
      await tester.enterText(fields.at(2), _newPassword);
      await tester.pump();
      await tapVisible(tester, find.text('Change password'));
      await pumpUntilFound(
        tester,
        find.text('That isn’t your current master password'),
      );

      await tester.enterText(fields.at(0), _password);
      await tester.pump();
      await tapVisible(tester, find.text('Change password'));
      await pumpUntilFound(tester, find.text('Master password changed'));
    });

    testWidgets('new Recovery Kit is shown once with Save / Print', (
      tester,
    ) async {
      await openSettingsRoute(tester, AppRoutes.newRecoveryKit);
      await pumpUntilFound(tester, find.text('Create new kit'));
      await tester.enterText(find.byType(TextField), _password);
      await tester.pump();
      await tapVisible(tester, find.text('Create new kit'));
      await pumpUntilFound(tester, find.text('Your new Recovery Kit'));
      expect(find.text('Save PDF'), findsOneWidget);
      expect(find.text('Print'), findsOneWidget);
      await tapVisible(tester, find.text('Print'));
      await settle(tester);
      expect(env.kitExporter.printed, hasLength(1));
      await tapVisible(tester, find.text('Done'));
      await settle(tester);
      expect(container.read(vaultControllerProvider).isUnlocked, isTrue);
    });
  });

  testWidgets('AuthLayout never overflows (tall content, big text)', (
    tester,
  ) async {
    env = await TestEnv.create();
    tester.view
      ..physicalSize = const Size(320, 480) * 3
      ..devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      MaterialApp(
        home: AuthLayout(
          footer: FilledButton(onPressed: () {}, child: const Text('Footer')),
          child: Column(
            children: [
              for (var i = 0; i < 12; i++)
                Text('A long line of explanatory text, number $i'),
              const Wrap(children: [Chip(label: Text('12+ characters'))]),
            ],
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(find.text('Footer'), 200);
    expect(find.text('Footer'), findsOneWidget);
  });
}
