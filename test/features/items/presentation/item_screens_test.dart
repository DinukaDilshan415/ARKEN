import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:arken/core/security/clipboard_provider.dart';
import 'package:arken/features/auth/presentation/controllers/vault_controller.dart';
import 'package:arken/features/items/data/item_providers.dart';
import 'package:arken/features/items/domain/vault_item.dart';

import '../../../helpers/pump_app.dart';
import '../../../helpers/test_env.dart';

const _strong = 'vR7#qL2!mZ9x@Tc4';

final _seed = <(String, ItemContent)>[
  (
    'login',
    const ItemContent(
      title: 'Gmail',
      fields: {'username': 'kasun@gmail.com', 'password': _strong},
      notes: 'Recovery phone ends in 4521.',
    ),
  ),
  (
    'login',
    const ItemContent(
      title: 'Facebook',
      fields: {'username': 'kasun.fb', 'password': 'password1'},
    ),
  ),
  (
    'card',
    const ItemContent(
      title: 'Visa',
      fields: {'cardNumber': '4111 1111 1111 1111', 'expiry': '12/27'},
    ),
  ),
  (
    'vehicle',
    const ItemContent(
      title: 'Vehicle insurance',
      fields: {
        'registrationNumber': 'CAB-1234',
        'insuranceExpiry': '2026-12-12',
      },
    ),
  ),
];

void main() {
  late TestEnv env;
  late ProviderContainer container;

  setUp(() async {
    env = await TestEnv.create();
    container = await env.unlockedWith(_seed);
  });
  tearDown(() => env.dispose());

  Future<void> openApp(WidgetTester tester) async {
    await pumpArkenApp(tester, env, container: container);
    await pumpUntilFound(tester, find.text('Categories'));
  }

  Future<void> openPasswords(WidgetTester tester) async {
    await openApp(tester);
    await tapVisible(tester, find.bySemanticsLabel(RegExp('^Passwords,')));
    await pumpUntilFound(tester, find.text('Search passwords'));
  }

  Future<void> openGmail(WidgetTester tester) async {
    await openPasswords(tester);
    await tapVisible(tester, find.text('Gmail'));
    await pumpUntilFound(tester, find.text('Move to trash'));
  }

  Future<List<VaultItem>> stored(WidgetTester tester) async => (await tester
      .runAsync(() => container.read(itemRepositoryProvider).getAll()))!;

  group('dashboard', () {
    testWidgets('shows greeting, stats, expiry and category counts', (
      tester,
    ) async {
      await openApp(tester);
      expect(find.text('Good afternoon'), findsOneWidget);
      expect(find.text('Your vault'), findsOneWidget);
      expect(find.text('Protected items'), findsOneWidget);
      expect(find.text('4'), findsOneWidget);
      expect(find.text('See all 4'), findsOneWidget);
      // Gmail strong (100) + Facebook weak (20) => 60.
      expect(find.text('Health 60'), findsOneWidget);
      expect(find.text('1 to fix'), findsOneWidget);
      expect(find.text('Never'), findsOneWidget);
      expect(find.text('Vehicle insurance'), findsOneWidget);
      expect(find.text('Expires in 14 days'), findsOneWidget);
      expect(find.bySemanticsLabel('Passwords, 2 items'), findsOneWidget);
      expect(find.bySemanticsLabel('Finance, 1 item'), findsOneWidget);
      expect(find.bySemanticsLabel('Vehicles, 1 item'), findsOneWidget);
      expect(find.bySemanticsLabel('Medical, 0 items'), findsOneWidget);
    });

    testWidgets('lock button locks the vault', (tester) async {
      await openApp(tester);
      await tapVisible(tester, find.byTooltip('Lock vault'));
      await pumpUntilFound(tester, find.text('Unlock vault'));
      expect(container.read(vaultControllerProvider).isUnlocked, isFalse);
    });

    testWidgets('bottom nav switches tabs', (tester) async {
      await openApp(tester);
      await tapVisible(tester, find.byTooltip('Security'));
      await pumpUntilFound(tester, find.text('Weak passwords'));
      expect(find.text('Facebook'), findsOneWidget);

      await tapVisible(tester, find.byTooltip('Search'));
      await pumpUntilFound(tester, find.text('Recently edited'));
      await tester.enterText(find.byType(TextField), 'visa');
      await tester.pump();
      expect(find.text('1 result'), findsOneWidget);
      expect(find.text('Visa'), findsOneWidget);
      // Secrets are never searchable.
      await tester.enterText(find.byType(TextField), '4111');
      await tester.pump();
      expect(find.text('No matches'), findsOneWidget);

      await tapVisible(tester, find.byTooltip('Home'));
      await pumpUntilFound(tester, find.text('Categories'));
    });
  });

  group('category list', () {
    testWidgets('lists items with weak badge and filters', (tester) async {
      await openPasswords(tester);
      expect(find.text('Passwords'), findsOneWidget);
      expect(find.bySemanticsLabel('2 items'), findsOneWidget);
      expect(find.text('Gmail'), findsOneWidget);
      expect(find.text('kasun@gmail.com'), findsOneWidget);
      expect(find.text('Facebook'), findsOneWidget);
      expect(find.text('Weak'), findsOneWidget);
      // Passwords never appear in the list.
      expect(find.text(_strong), findsNothing);

      await tapVisible(tester, find.text('Weak · 1'));
      expect(find.text('Gmail'), findsNothing);
      expect(find.text('Facebook'), findsOneWidget);

      await tapVisible(tester, find.text('Favourites'));
      expect(find.text('No passwords yet'), findsNothing);
      expect(find.text('Nothing matches'), findsOneWidget);

      await tapVisible(tester, find.text('All'));
      await tester.enterText(find.byType(TextField), 'gmail');
      await tester.pump();
      expect(find.text('Gmail'), findsOneWidget);
      expect(find.text('Facebook'), findsNothing);
    });

    testWidgets('sort toggles between recent and A–Z', (tester) async {
      await tester.runAsync(
        () => container
            .read(itemRepositoryProvider)
            .create(
              templateId: 'login',
              content: const ItemContent(title: 'Zoom'),
            ),
      );
      await openPasswords(tester);
      double y(String text) => tester.getTopLeft(find.text(text)).dy;

      // Recent first: Zoom (newest), Facebook, Gmail.
      expect(y('Zoom'), lessThan(y('Facebook')));
      expect(y('Facebook'), lessThan(y('Gmail')));

      await tapVisible(
        tester,
        find.byTooltip('Sorted by recent · tap for A–Z'),
      );
      // A–Z: Facebook, Gmail, Zoom.
      expect(y('Facebook'), lessThan(y('Gmail')));
      expect(y('Gmail'), lessThan(y('Zoom')));
      expect(find.byTooltip('Sorted A–Z · tap for recent'), findsOneWidget);
    });
  });

  group('item detail', () {
    testWidgets('masks the password until revealed', (tester) async {
      await openGmail(tester);
      expect(find.text('Login · Passwords'), findsOneWidget);
      expect(find.text('kasun@gmail.com'), findsOneWidget);
      expect(find.text(_strong), findsNothing);
      expect(
        find.textContaining('Password · Very strong', findRichText: true),
        findsOneWidget,
      );
      expect(find.text('Recovery phone ends in 4521.'), findsOneWidget);

      await tapVisible(tester, find.byTooltip('Show Password'));
      expect(find.text(_strong), findsOneWidget);
      await tapVisible(tester, find.byTooltip('Hide Password'));
      expect(find.text(_strong), findsNothing);
    });

    testWidgets('copy puts the value on the clipboard and says so', (
      tester,
    ) async {
      await openGmail(tester);
      await tapVisible(tester, find.byTooltip('Copy Password'));
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump();
      expect(env.clipboard.current, _strong);
      expect(find.text('Password copied · clears in 30s'), findsOneWidget);
      final clipboardService = container.read(clipboardServiceProvider);
      expect(clipboardService.hasPendingClear, isTrue);
      await tester.runAsync(clipboardService.clearNow);
      expect(env.clipboard.current, '');
    });

    testWidgets('locking clears a copied value immediately', (tester) async {
      await openGmail(tester);
      await tapVisible(tester, find.byTooltip('Copy Username or email'));
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      expect(env.clipboard.current, 'kasun@gmail.com');

      container.read(vaultControllerProvider.notifier).lock();
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      expect(env.clipboard.current, '');
    });

    testWidgets('favourite toggles and persists', (tester) async {
      await openGmail(tester);
      await tapVisible(tester, find.byTooltip('Add to favourites'));
      await pumpUntilFound(tester, find.byTooltip('Remove from favourites'));
      final gmail = (await stored(tester))
          .firstWhere((i) => i.title == 'Gmail');
      expect(gmail.content.favorite, isTrue);
    });

    testWidgets('move to trash removes it from the list, undo restores', (
      tester,
    ) async {
      await openGmail(tester);
      await tapVisible(tester, find.text('Move to trash'));
      await pumpUntilFound(tester, find.text('“Gmail” moved to trash'));
      await pumpUntilFound(tester, find.bySemanticsLabel('1 item'));
      expect(find.text('Gmail'), findsNothing);

      await tester.tap(find.text('Undo'));
      await pumpUntilFound(tester, find.bySemanticsLabel('2 items'));
      expect(find.text('Gmail'), findsOneWidget);
    });
  });

  group('add / edit form', () {
    Future<void> openNewItem(WidgetTester tester) async {
      await openApp(tester);
      await tapVisible(tester, find.bySemanticsLabel('Add item'));
      await pumpUntilFound(tester, find.text('New item'));
    }

    testWidgets('fields come from the selected template', (tester) async {
      await openNewItem(tester);
      expect(find.text('Username or email'), findsOneWidget);
      expect(find.text('Password'), findsOneWidget);
      expect(find.text('Generate'), findsOneWidget);

      await tapVisible(tester, find.text('Card'));
      expect(find.text('Card number *'), findsOneWidget);
      expect(find.text('Expiry (MM/YY)'), findsOneWidget);
      expect(find.text('Username or email'), findsNothing);
      expect(find.text('Generate'), findsNothing);

      await tapVisible(tester, find.text('Wi-Fi'));
      expect(find.text('Network name (SSID) *'), findsOneWidget);
      expect(find.text('Generate'), findsOneWidget);
    });

    testWidgets('shows validation errors instead of saving', (tester) async {
      await openNewItem(tester);
      await tapVisible(tester, find.text('Card'));
      await tester.enterText(find.byType(TextField).at(3), '13/99'); // expiry
      await tapVisible(tester, find.text('Save to vault'));
      expect(find.text('Title is required'), findsOneWidget);
      expect(find.text('Card number is required'), findsOneWidget);
      expect(find.text('Use MM/YY'), findsOneWidget);
      expect(await stored(tester), hasLength(4));
    });

    testWidgets('generate fills a strong password; save opens the item', (
      tester,
    ) async {
      await openNewItem(tester);
      await tester.enterText(find.byType(TextField).at(0), 'GitHub');
      await tester.enterText(find.byType(TextField).at(1), 'kasunp');
      await tapVisible(tester, find.text('Generate'));

      final password = tester
          .widget<TextField>(find.byType(TextField).at(2))
          .controller!
          .text;
      expect(password, hasLength(16));
      expect(find.text('Very strong'), findsOneWidget);

      await tapVisible(tester, find.text('Save to vault'));
      await pumpUntilFound(tester, find.text('Move to trash'));
      expect(find.text('GitHub'), findsOneWidget);

      final saved = (await stored(tester))
          .firstWhere((i) => i.title == 'GitHub');
      expect(saved.templateId, 'login');
      expect(saved.content.fields, {
        'username': 'kasunp',
        'password': password,
      });
    });

    testWidgets('category add button preselects its template', (tester) async {
      await openApp(tester);
      await tapVisible(tester, find.bySemanticsLabel('Vehicles, 1 item'));
      await pumpUntilFound(tester, find.byTooltip('Add to Vehicles'));
      await tapVisible(tester, find.byTooltip('Add to Vehicles'));
      await pumpUntilFound(tester, find.text('Registration number *'));
    });

    testWidgets('edit saves changes and keeps the template', (tester) async {
      await openGmail(tester);
      await tapVisible(tester, find.byTooltip('Edit'));
      await pumpUntilFound(tester, find.text('Edit item'));
      // No template switching while editing.
      expect(find.text('Card'), findsNothing);
      final title = find.byType(TextField).first;
      expect(tester.widget<TextField>(title).controller!.text, 'Gmail');

      await tester.enterText(title, 'Gmail (personal)');
      await tapVisible(tester, find.text('Save to vault'));
      await pumpUntilFound(tester, find.text('Move to trash'));
      expect(find.text('Gmail (personal)'), findsOneWidget);

      final saved = (await stored(tester))
          .firstWhere((i) => i.title == 'Gmail (personal)');
      expect(saved.revision, 2);
      expect(saved.content.fields['password'], _strong);
    });

    testWidgets('cancel with changes asks before discarding', (tester) async {
      await openNewItem(tester);
      await tester.enterText(find.byType(TextField).at(0), 'Draft');
      await tapVisible(tester, find.byTooltip('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Discard changes?'), findsOneWidget);
      await tester.tap(find.text('Discard'));
      await pumpUntilFound(tester, find.text('Categories'));
      expect(await stored(tester), hasLength(4));
    });
  });
}
