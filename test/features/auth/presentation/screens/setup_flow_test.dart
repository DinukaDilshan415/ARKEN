import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:arken/features/auth/presentation/controllers/vault_controller.dart';

import '../../../../helpers/pump_app.dart';
import '../../../../helpers/test_env.dart';

const _good = 'Coffee at 7am, always!';

void main() {
  late TestEnv env;

  setUp(() async => env = await TestEnv.create());
  tearDown(() => env.dispose());

  Finder field(int i) => find.byType(TextField).at(i);

  testWidgets('without a vault the app opens on step 1', (tester) async {
    await pumpArkenApp(tester, env);
    expect(find.text('Create your master password'), findsOneWidget);
    expect(find.text('Step 1 of 3'), findsOneWidget);
    expect(isButtonEnabled(tester, 'Continue'), isFalse);
  });

  testWidgets('strength meter and checklist react to input', (tester) async {
    await pumpArkenApp(tester, env);

    await tester.enterText(field(0), 'abc');
    await tester.pump();
    expect(find.text('Weak'), findsOneWidget);
    expect(
      find.bySemanticsLabel('At least 12 characters: not met'),
      findsOneWidget,
    );

    await tester.enterText(field(0), _good);
    await tester.pump();
    expect(find.text('Very strong'), findsOneWidget);
    expect(
      find.bySemanticsLabel('At least 12 characters: met'),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel('Numbers and symbols: met'), findsOneWidget);
    expect(find.bySemanticsLabel('Passwords match: not met'), findsOneWidget);
    expect(isButtonEnabled(tester, 'Continue'), isFalse);

    await tester.enterText(field(1), _good);
    await tester.pump();
    expect(find.bySemanticsLabel('Passwords match: met'), findsOneWidget);
    expect(isButtonEnabled(tester, 'Continue'), isTrue);

    await tester.enterText(field(1), '${_good}x');
    await tester.pump();
    expect(isButtonEnabled(tester, 'Continue'), isFalse);
  });

  testWidgets('weak but long matching password cannot continue', (
    tester,
  ) async {
    await pumpArkenApp(tester, env);
    await tester.enterText(field(0), 'passwordpassword');
    await tester.enterText(field(1), 'passwordpassword');
    await tester.pump();
    expect(isButtonEnabled(tester, 'Continue'), isFalse);
  });

  testWidgets('full setup: password → recovery kit → fingerprint → dashboard', (
    tester,
  ) async {
    final container = await pumpArkenApp(tester, env);

    // Step 1
    await tester.enterText(field(0), _good);
    await tester.enterText(field(1), _good);
    await tester.pump();
    await tapVisible(tester, find.text('Continue'));
    await pumpUntilFound(tester, find.text('Save your Recovery Kit'));

    // Step 2: nothing saved yet; key shown as 13 groups of 4.
    expect(find.text('Step 2 of 3'), findsOneWidget);
    expect(container.read(vaultControllerProvider).hasVault, isFalse);
    final groups = find.byWidgetPredicate(
      (w) => w is Text && RegExp(r'^[0-9A-Z]{4}$').hasMatch(w.data ?? ''),
    );
    expect(groups, findsNWidgets(13));

    const cta = 'Continue to set up fingerprint';
    expect(isButtonEnabled(tester, cta), isFalse);
    await tapVisible(tester, find.byType(Checkbox));
    await tester.pump();
    expect(isButtonEnabled(tester, cta), isTrue);

    await tapVisible(tester, find.text(cta));
    await pumpUntilFound(tester, find.text('Step 3 of 3'));

    // Vault now persisted and unlocked.
    expect(container.read(vaultControllerProvider).isUnlocked, isTrue);
    expect(await env.db.select(env.db.vaultMetaTable).get(), hasLength(1));

    // Step 3
    expect(find.text('Unlock with fingerprint'), findsOneWidget);
    await tapVisible(tester, find.text('Enable fingerprint unlock'));
    await pumpUntilFound(tester, find.text('Your Vault'));
    expect(container.read(vaultControllerProvider).biometricsEnabled, isTrue);
  });

  testWidgets('back from the recovery kit discards the setup', (tester) async {
    final container = await pumpArkenApp(tester, env);
    await tester.enterText(field(0), _good);
    await tester.enterText(field(1), _good);
    await tester.pump();
    await tapVisible(tester, find.text('Continue'));
    await pumpUntilFound(tester, find.text('Save your Recovery Kit'));

    await tapVisible(tester, find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Create your master password'), findsOneWidget);
    expect(container.read(vaultControllerProvider).hasVault, isFalse);
  });

  testWidgets('step 3 offers Finish when biometrics are unavailable', (
    tester,
  ) async {
    env.biometrics.available = false;
    await pumpArkenApp(tester, env);
    await tester.enterText(field(0), _good);
    await tester.enterText(field(1), _good);
    await tester.pump();
    await tapVisible(tester, find.text('Continue'));
    await pumpUntilFound(tester, find.text('Save your Recovery Kit'));
    await tapVisible(tester, find.byType(Checkbox));
    await tester.pump();
    await tapVisible(tester, find.text('Continue to set up fingerprint'));
    await pumpUntilFound(tester, find.text('Step 3 of 3'));

    expect(find.text('Finish'), findsOneWidget);
    await tapVisible(tester, find.text('Finish'));
    await pumpUntilFound(tester, find.text('Your Vault'));
  });
}
