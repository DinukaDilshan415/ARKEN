import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:arken/core/router/app_router.dart';
import 'package:arken/core/router/app_routes.dart';
import 'package:arken/features/auth/presentation/controllers/vault_controller.dart';
import 'package:arken/features/settings/data/settings_repository.dart';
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

  Future<void> openSettings(WidgetTester tester) async {
    await pumpArkenApp(tester, env, container: container);
    await pumpUntilFound(tester, find.text('Categories'));
    await tapVisible(tester, find.byTooltip('Settings'));
    await pumpUntilFound(tester, find.text('Auto-lock'));
  }

  Future<AppSettings> stored(WidgetTester tester) async =>
      (await tester.runAsync(() => SettingsRepository(env.db).load()))!;

  Finder switchFor(String title) => find.descendant(
    of: find.ancestor(of: find.text(title), matching: find.byType(InkWell)),
    matching: find.byType(Switch),
  );

  testWidgets('shows security, backup and about sections', (tester) async {
    await openSettings(tester);
    expect(find.text('SECURITY'), findsOneWidget);
    expect(find.text('Auto-lock'), findsOneWidget);
    expect(find.text('After 5 minutes of inactivity'), findsOneWidget);
    expect(find.text('Lock when leaving the app'), findsOneWidget);
    expect(find.text('Unlock with fingerprint'), findsOneWidget);
    expect(
      find.text('Copied items clear after 30 seconds and when the vault locks'),
      findsOneWidget,
    );
    await tester.scrollUntilVisible(find.text('Storage'), 200);
    expect(find.text('Back up vault'), findsOneWidget);
    expect(find.text('Restore from backup'), findsOneWidget);
  });

  testWidgets('auto-lock delay is chosen from a sheet and saved', (
    tester,
  ) async {
    await openSettings(tester);
    await tapVisible(tester, find.text('Auto-lock'));
    await pumpUntilFound(tester, find.text('15 minutes'));
    await tester.tap(find.text('15 minutes'));
    await pumpUntilFound(tester, find.text('After 15 minutes of inactivity'));

    expect(
      container.read(settingsControllerProvider).autoLockDelay,
      AutoLockDelay.fifteenMinutes,
    );
    expect((await stored(tester)).autoLockDelay, AutoLockDelay.fifteenMinutes);
  });

  testWidgets('"Never" explains itself', (tester) async {
    await openSettings(tester);
    await tapVisible(tester, find.text('Auto-lock'));
    await pumpUntilFound(tester, find.text('Not recommended'));
    await tester.tap(find.text('Never'));
    await pumpUntilFound(tester, find.text('Only when you lock it yourself'));
  });

  testWidgets('lock-on-leave switch is saved', (tester) async {
    await openSettings(tester);
    await tapVisible(tester, switchFor('Lock when leaving the app'));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    expect(container.read(settingsControllerProvider).lockOnBackground, false);
    expect((await stored(tester)).lockOnBackground, isFalse);
  });

  testWidgets('biometric switch turns fingerprint unlock on and off', (
    tester,
  ) async {
    await openSettings(tester);
    await tapVisible(tester, switchFor('Unlock with fingerprint'));
    await pumpUntilFound(
      tester,
      find.byWidgetPredicate(
        (w) => w is Switch && w.value,
        description: 'an enabled switch',
      ),
    );
    expect(container.read(vaultControllerProvider).biometricsEnabled, isTrue);

    await tapVisible(tester, switchFor('Unlock with fingerprint'));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
    expect(container.read(vaultControllerProvider).biometricsEnabled, isFalse);
  });

  testWidgets('biometrics unavailable: switch disabled', (tester) async {
    env.biometrics.available = false;
    await openSettings(tester);
    expect(find.text('Not available on this device'), findsOneWidget);
    expect(
      tester.widget<Switch>(switchFor('Unlock with fingerprint')).onChanged,
      isNull,
    );
  });

  testWidgets('"Lock vault now" locks', (tester) async {
    await openSettings(tester);
    await tester.scrollUntilVisible(find.text('Lock vault now'), 200);
    await tapVisible(tester, find.text('Lock vault now'));
    await pumpUntilFound(tester, find.text('Unlock vault'));
    expect(container.read(vaultControllerProvider).isUnlocked, isFalse);
  });

  testWidgets('backup row opens the backup page', (tester) async {
    await openSettings(tester);
    await tester.scrollUntilVisible(find.text('Back up vault'), 200);
    await tapVisible(tester, find.text('Back up vault'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(
      container.read(appRouterProvider).state.matchedLocation,
      AppRoutes.backup,
    );
  });
}
