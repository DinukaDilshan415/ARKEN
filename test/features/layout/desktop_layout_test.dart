import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:arken/core/router/app_router.dart';
import 'package:arken/core/widgets/app_sidebar.dart';
import 'package:arken/features/auth/presentation/controllers/vault_controller.dart';
import 'package:arken/features/items/data/item_providers.dart';
import 'package:arken/features/items/domain/vault_item.dart';
import 'package:arken/features/items/presentation/widgets/item_list_pane.dart';
import 'package:arken/features/items/presentation/widgets/item_tile.dart';
import 'package:arken/features/items/presentation/widgets/vault_workspace.dart';

import '../../helpers/pump_app.dart';
import '../../helpers/test_env.dart';

const _desktop = Size(1280, 800);
const _compact = Size(960, 720);
const _phone = Size(390, 900);

void main() {
  late TestEnv env;
  late ProviderContainer container;

  setUp(() async {
    env = await TestEnv.create();
    container = await env.unlockedWith([
      (
        'login',
        const ItemContent(
          title: 'Gmail',
          fields: {'username': 'kasun@gmail.com', 'password': 'Pw-gmail-1!'},
        ),
      ),
      (
        'login',
        const ItemContent(
          title: 'GitHub',
          fields: {'username': 'kasunp', 'password': 'Pw-github-1!'},
        ),
      ),
      (
        'card',
        const ItemContent(title: 'Visa', fields: {'cardNumber': '4111'}),
      ),
    ]);
  });
  tearDown(() => env.dispose());

  String location() => container.read(appRouterProvider).state.matchedLocation;

  Future<void> openApp(WidgetTester tester, {Size size = _desktop}) async {
    await pumpArkenApp(tester, env, container: container, size: size);
    await pumpUntilFound(tester, find.text('Categories'));
  }

  Finder sidebarEntry(String label) =>
      find.descendant(of: find.byType(AppSidebar), matching: find.text(label));

  Finder inList(String text) =>
      find.descendant(of: find.byType(ItemListPane), matching: find.text(text));

  group('wide (1280px)', () {
    testWidgets('sidebar replaces the bottom bar', (tester) async {
      await openApp(tester);
      expect(find.byType(AppSidebar), findsOneWidget);
      expect(find.bySemanticsLabel('Add item'), findsNothing); // bottom bar +
      expect(sidebarEntry('Overview'), findsOneWidget);
      expect(sidebarEntry('New item'), findsOneWidget);
      expect(find.bySemanticsLabel('Passwords, 2'), findsOneWidget);
      expect(find.bySemanticsLabel('All items, 3'), findsOneWidget);
      expect(sidebarEntry('Lock vault'), findsOneWidget);
    });

    testWidgets('category: sidebar + list + empty detail', (tester) async {
      await openApp(tester);
      await tapVisible(tester, sidebarEntry('Passwords'));
      await pumpUntilFound(tester, find.text('Select an item'));
      expect(location(), '/category/passwords');
      expect(find.byType(AppSidebar), findsOneWidget);
      expect(inList('Gmail'), findsOneWidget);
      expect(inList('GitHub'), findsOneWidget);
      expect(inList('Visa'), findsNothing);
      // Embedded list: no back button; add button in its header.
      expect(find.byTooltip('Back'), findsNothing);
      expect(find.byTooltip('Add to Passwords'), findsOneWidget);
    });

    testWidgets('selecting an item shows it next to the list', (tester) async {
      await openApp(tester);
      await tapVisible(tester, sidebarEntry('Passwords'));
      await pumpUntilFound(tester, find.text('Select an item'));
      await tapVisible(tester, inList('Gmail'));
      await pumpUntilFound(tester, find.text('Move to trash'));

      // All three panes at once.
      expect(find.byType(AppSidebar), findsOneWidget);
      expect(inList('GitHub'), findsOneWidget);
      expect(find.text('Login · Passwords'), findsOneWidget);
      expect(find.text('Select an item'), findsNothing);
      expect(find.byTooltip('Back'), findsNothing);
      // Selection is highlighted in the list.
      ItemTile tile(String title) => tester.widget<ItemTile>(
        find.ancestor(of: inList(title), matching: find.byType(ItemTile)),
      );
      expect(tile('Gmail').selected, isTrue);
      expect(tile('GitHub').selected, isFalse);

      // Switching items replaces the detail; the list stays.
      await tapVisible(tester, inList('GitHub'));
      await pumpUntilFound(tester, find.text('kasunp'));
      expect(inList('Gmail'), findsOneWidget);
    });

    testWidgets('search typed in the list survives selecting an item', (
      tester,
    ) async {
      await openApp(tester);
      await tapVisible(tester, sidebarEntry('All items'));
      await pumpUntilFound(tester, find.text('Select an item'));
      final search = find.descendant(
        of: find.byType(ItemListPane),
        matching: find.byType(TextField),
      );
      await tester.enterText(search, 'git');
      await tester.pump();
      expect(inList('Gmail'), findsNothing);
      await tapVisible(tester, inList('GitHub'));
      await pumpUntilFound(tester, find.text('Move to trash'));
      expect(tester.widget<TextField>(search).controller!.text, 'git');
      expect(inList('Gmail'), findsNothing);
    });

    testWidgets('edit opens in the detail pane and saves back to it', (
      tester,
    ) async {
      await openApp(tester);
      await tapVisible(tester, sidebarEntry('Passwords'));
      await pumpUntilFound(tester, find.text('Select an item'));
      await tapVisible(tester, inList('Gmail'));
      await pumpUntilFound(tester, find.text('Edit'));
      await tapVisible(tester, find.text('Edit'));
      await pumpUntilFound(tester, find.text('Edit item'));
      expect(find.byType(AppSidebar), findsOneWidget);
      expect(inList('GitHub'), findsOneWidget);

      final title = find.byWidgetPredicate(
        (w) => w is TextField && w.controller?.text == 'Gmail',
      );
      await tester.enterText(title, 'Gmail (work)');
      await tapVisible(tester, find.text('Save to vault'));
      await pumpUntilFound(tester, find.text('Move to trash'));
      expect(location(), startsWith('/items/'));
      expect(inList('Gmail (work)'), findsOneWidget);
    });

    testWidgets('cancel edit returns to the item', (tester) async {
      await openApp(tester);
      await tapVisible(tester, sidebarEntry('Passwords'));
      await pumpUntilFound(tester, find.text('Select an item'));
      await tapVisible(tester, inList('Gmail'));
      await pumpUntilFound(tester, find.text('Edit'));
      await tapVisible(tester, find.text('Edit'));
      await pumpUntilFound(tester, find.text('Edit item'));
      await tapVisible(tester, find.byTooltip('Cancel'));
      await pumpUntilFound(tester, find.text('Move to trash'));
      expect(find.text('Login · Passwords'), findsOneWidget);
    });

    testWidgets('new item from the sidebar opens the form in the pane', (
      tester,
    ) async {
      await openApp(tester);
      await tapVisible(tester, sidebarEntry('New item'));
      await pumpUntilFound(tester, find.text('New item').last);
      expect(find.byType(VaultWorkspace), findsOneWidget);
      expect(find.text('Username or email'), findsOneWidget);
    });

    testWidgets('trash returns to the category with nothing selected', (
      tester,
    ) async {
      await openApp(tester);
      await tapVisible(tester, sidebarEntry('Passwords'));
      await pumpUntilFound(tester, find.text('Select an item'));
      await tapVisible(tester, inList('Gmail'));
      await pumpUntilFound(tester, find.text('Move to trash'));
      await tapVisible(tester, find.text('Move to trash'));
      await pumpUntilFound(tester, find.text('Select an item'));
      expect(location(), '/category/passwords');
      expect(inList('Gmail'), findsNothing);
    });

    testWidgets('tabs keep the sidebar; Lock locks', (tester) async {
      await openApp(tester);
      await tapVisible(tester, sidebarEntry('Settings'));
      await pumpUntilFound(tester, find.text('Auto-lock'));
      expect(find.byType(AppSidebar), findsOneWidget);
      await tapVisible(tester, sidebarEntry('Security'));
      await pumpUntilFound(
        tester,
        find.textContaining('vault health', findRichText: true),
      );
      await tapVisible(tester, sidebarEntry('Lock vault'));
      await pumpUntilFound(tester, find.text('Unlock vault'));
      expect(container.read(vaultControllerProvider).isUnlocked, isFalse);
    });

    testWidgets('dashboard category tiles open the workspace', (tester) async {
      await openApp(tester);
      await tapVisible(tester, find.bySemanticsLabel('Finance, 1 item'));
      await pumpUntilFound(tester, find.text('Select an item'));
      expect(inList('Visa'), findsOneWidget);
    });
  });

  group('compact sidebar (960px)', () {
    testWidgets('icons only, three panes still fit', (tester) async {
      await openApp(tester, size: _compact);
      expect(sidebarEntry('Overview'), findsNothing);
      expect(find.byTooltip('Passwords'), findsOneWidget);
      expect(
        tester.getSize(find.byType(AppSidebar)).width,
        AppSidebar.compactWidth,
      );
      await tapVisible(tester, find.byTooltip('Passwords'));
      await pumpUntilFound(tester, find.text('Select an item'));
      await tapVisible(tester, inList('Gmail'));
      await pumpUntilFound(tester, find.text('Move to trash'));
      // Detail pane keeps a usable width.
      final detailWidth = tester
          .getSize(
            find
                .ancestor(
                  of: find.text('Move to trash'),
                  matching: find.byType(Expanded),
                )
                .first,
          )
          .width;
      expect(detailWidth, greaterThan(500));
    });
  });

  group('resizing', () {
    testWidgets('crossing 800px switches layouts live', (tester) async {
      await openApp(tester);
      await tapVisible(tester, sidebarEntry('Passwords'));
      await pumpUntilFound(tester, find.text('Select an item'));

      tester.view.physicalSize = _phone * 3;
      await tester.pump();
      await pumpUntilFound(tester, find.byTooltip('Back'));
      expect(find.byType(AppSidebar), findsNothing);
      expect(find.byTooltip('Add to Passwords'), findsOneWidget); // FAB
      expect(find.text('Gmail'), findsOneWidget);

      tester.view.physicalSize = _desktop * 3;
      await tester.pump();
      await pumpUntilFound(tester, find.text('Select an item'));
      expect(find.byType(AppSidebar), findsOneWidget);
    });

    testWidgets('phones are unchanged: bottom bar, full-screen pages', (
      tester,
    ) async {
      await openApp(tester, size: _phone);
      expect(find.byType(AppSidebar), findsNothing);
      expect(find.bySemanticsLabel('Add item'), findsOneWidget);
      await tapVisible(tester, find.bySemanticsLabel(RegExp('^Passwords,')));
      await pumpUntilFound(tester, find.byTooltip('Back'));
      expect(find.byType(VaultWorkspace), findsNothing);
    });
  });

  test('item ids exist for routes', () async {
    expect(await container.read(itemRepositoryProvider).getAll(), hasLength(3));
  });
}
