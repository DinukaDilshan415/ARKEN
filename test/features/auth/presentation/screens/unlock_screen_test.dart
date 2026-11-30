import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:arken/features/auth/domain/vault_meta.dart';
import 'package:arken/features/auth/presentation/controllers/vault_controller.dart';

import '../../../../helpers/pump_app.dart';
import '../../../../helpers/test_env.dart';

const _password = 'Coffee at 7am, always!';

void main() {
  late TestEnv env;
  late VaultMeta meta;

  setUp(() async {
    env = await TestEnv.create();
    (meta, _) = await env.createVault(_password);
  });
  tearDown(() => env.dispose());

  testWidgets('shows branding, password field and links', (tester) async {
    await pumpArkenApp(tester, env, meta: meta);
    expect(find.text('ARKEN'), findsOneWidget);
    expect(find.text('Master password'), findsOneWidget);
    expect(find.text('Unlock vault'), findsOneWidget);
    expect(find.text('Use Recovery Kit'), findsOneWidget);
    expect(find.text('Restore backup'), findsOneWidget);
    expect(
      find.text('Stored only on this device · never uploaded'),
      findsOneWidget,
    );
    // Biometrics not enabled yet.
    expect(find.byTooltip('Unlock with fingerprint'), findsNothing);
  });

  testWidgets('password visibility toggles', (tester) async {
    await pumpArkenApp(tester, env, meta: meta);
    TextField field() => tester.widget<TextField>(find.byType(TextField));
    expect(field().obscureText, isTrue);
    await tester.tap(find.byTooltip('Show password'));
    await tester.pump();
    expect(field().obscureText, isFalse);
  });

  testWidgets('empty password shows an error', (tester) async {
    await pumpArkenApp(tester, env, meta: meta);
    await tester.tap(find.text('Unlock vault'));
    await tester.pump();
    expect(find.text('Enter your master password'), findsOneWidget);
  });

  testWidgets('wrong password shows an error and stays locked', (tester) async {
    final container = await pumpArkenApp(tester, env, meta: meta);
    await tester.enterText(find.byType(TextField), 'not my password');
    await tester.tap(find.text('Unlock vault'));
    await pumpUntilFound(tester, find.text('Incorrect master password'));
    expect(container.read(vaultControllerProvider).isUnlocked, isFalse);
  });

  testWidgets('correct password opens the dashboard', (tester) async {
    final container = await pumpArkenApp(tester, env, meta: meta);
    await tester.enterText(find.byType(TextField), _password);
    await tester.tap(find.text('Unlock vault'));
    await pumpUntilFound(tester, find.text('Your vault'));
    expect(container.read(vaultControllerProvider).isUnlocked, isTrue);
  });

  testWidgets('"Forgot password?" opens recovery and comes back', (
    tester,
  ) async {
    await pumpArkenApp(tester, env, meta: meta);
    await tester.tap(find.text('Use Recovery Kit'));
    await tester.pumpAndSettle();
    expect(find.text('Recover vault'), findsWidgets);
    await tester.tap(find.text('Back to unlock'));
    await tester.pumpAndSettle();
    expect(find.text('Unlock vault'), findsOneWidget);
  });

  testWidgets('"Restore from backup" explains it needs an unlocked vault', (
    tester,
  ) async {
    await pumpArkenApp(tester, env, meta: meta);
    await tester.ensureVisible(find.text('Restore backup'));
    await tester.tap(find.text('Restore backup'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Unlock your vault first'), findsOneWidget);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Unlock your vault first'), findsNothing);
  });

  group('fingerprint', () {
    Future<VaultMeta> withBiometrics() async {
      final c = env.container(meta: meta);
      final vault = c.read(vaultControllerProvider.notifier);
      await vault.unlockWithPassword(_password);
      await vault.enableBiometrics();
      return c.read(vaultControllerProvider).meta!;
    }

    testWidgets('unlocks without the password', (tester) async {
      final bioMeta = (await tester.runAsync(withBiometrics))!;
      final container = await pumpArkenApp(tester, env, meta: bioMeta);

      expect(find.byTooltip('Unlock with fingerprint'), findsOneWidget);
      await tester.tap(find.byTooltip('Unlock with fingerprint'));
      await pumpUntilFound(tester, find.text('Your vault'));
      expect(container.read(vaultControllerProvider).isUnlocked, isTrue);
    });

    testWidgets('cancelled prompt stays on unlock', (tester) async {
      final bioMeta = (await tester.runAsync(withBiometrics))!;
      env.biometrics.approve = false;
      final container = await pumpArkenApp(tester, env, meta: bioMeta);

      await tester.tap(find.byTooltip('Unlock with fingerprint'));
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();
      expect(container.read(vaultControllerProvider).isUnlocked, isFalse);
      expect(find.text('Unlock vault'), findsOneWidget);
    });

    testWidgets('invalidated key hides the button and explains why', (
      tester,
    ) async {
      final bioMeta = (await tester.runAsync(withBiometrics))!;
      env.biometrics.invalidated = true;
      await pumpArkenApp(tester, env, meta: bioMeta);

      await tester.tap(find.byTooltip('Unlock with fingerprint'));
      await pumpUntilFound(tester, find.textContaining('was reset'));
      expect(find.byTooltip('Unlock with fingerprint'), findsNothing);
    });
  });
}
