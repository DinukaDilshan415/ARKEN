import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:arken/core/router/app_router.dart';
import 'package:arken/core/router/app_routes.dart';
import 'package:arken/features/auth/presentation/controllers/vault_controller.dart';
import 'package:arken/features/items/data/item_providers.dart';
import 'package:arken/features/items/domain/vault_item.dart';
import 'package:arken/features/items/presentation/controllers/items_controller.dart';

import '../../../helpers/pump_app.dart';
import '../../../helpers/test_env.dart';

const _strong = 'vR7#qL2!mZ9x@Tc4';
const _weak = 'password1';

void main() {
  late TestEnv env;
  late ProviderContainer container;
  late String gmailId;

  setUp(() async {
    env = await TestEnv.create();
    container = await env.unlockedWith([
      (
        'login',
        const ItemContent(
          title: 'Gmail',
          fields: {'username': 'kasun@gmail.com', 'password': _weak},
        ),
      ),
    ]);
    final repo = container.read(itemRepositoryProvider);
    final gmail = (await repo.getAll()).single;
    gmailId = gmail.id;
    // One edit: the weak password now lives only in history.
    await repo.updateItem(
      gmail,
      gmail.content.copyWith(
        fields: {...gmail.content.fields, 'password': _strong},
      ),
    );
  });
  tearDown(() => env.dispose());

  Future<void> open(WidgetTester tester, String location, Finder ready) async {
    await pumpArkenApp(tester, env, container: container);
    await pumpUntilFound(tester, find.text('Categories'));
    container.read(appRouterProvider).go(location);
    await pumpUntilFound(tester, ready);
  }

  Future<void> openVersion(WidgetTester tester) async {
    await open(
      tester,
      AppRoutes.itemHistory(gmailId),
      find.textContaining('Version 1 · Changed: Password · '),
    );
    await tapVisible(tester, find.textContaining('Version 1 · Changed'));
    await pumpUntilFound(tester, find.text('Restore this version'));
  }

  testWidgets('item detail shows the History card with a count', (
    tester,
  ) async {
    await open(
      tester,
      AppRoutes.itemDetail(gmailId),
      find.text('Move to trash'),
    );
    await tester.scrollUntilVisible(
      find.text('History'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await pumpUntilFound(tester, find.bySemanticsLabel('1 versions'));
    expect(
      find.text('ARKEN keeps your last 3 versions of this item.'),
      findsOneWidget,
    );
  });

  testWidgets('history lists versions as "Version n · Changed: … · date"', (
    tester,
  ) async {
    await open(
      tester,
      AppRoutes.itemHistory(gmailId),
      find.text('Version history'),
    );
    await pumpUntilFound(
      tester,
      find.textContaining(
        RegExp(
          r'^Version 1 · Changed: Password · \d+ \w+ \d{4}, \d+:\d\d [AP]M$',
        ),
      ),
    );
  });

  testWidgets('a version is read-only, masked and highlights changes', (
    tester,
  ) async {
    await openVersion(tester);
    expect(find.text('Version 1'), findsOneWidget);
    // Secret masked until revealed.
    expect(find.text(_weak), findsNothing);
    expect(
      find.text('Password · Weak · Changed', findRichText: true),
      findsOneWidget,
    );
    await tapVisible(tester, find.byTooltip('Show Password'));
    expect(find.text(_weak), findsOneWidget);

    // Copy uses the auto-clearing clipboard.
    await tapVisible(tester, find.byTooltip('Copy Password'));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    expect(env.clipboard.current, _weak);
    expect(find.text('Password copied · clears in 30s'), findsOneWidget);
    await tester.pump(const Duration(seconds: 31));
    expect(env.clipboard.current, isEmpty, reason: 'cleared after 30 s');
    // No editing controls on a version.
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('restore asks first, then swaps current into history', (
    tester,
  ) async {
    await openVersion(tester);
    await tapVisible(tester, find.text('Restore this version'));
    expect(find.text('Restore version 1?'), findsOneWidget);
    await tester.tap(find.text('Restore'));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await pumpUntilFound(tester, find.text('Version 1 restored'));

    final repo = container.read(itemRepositoryProvider);
    final gmail = (await tester.runAsync(() => repo.getById(gmailId)))!;
    expect(gmail.content.fields['password'], _weak);
    final history = (await tester.runAsync(() => repo.history(gmailId)))!;
    expect(history, hasLength(2));
    expect(history.first.content.fields['password'], _strong);
  });

  testWidgets('delete asks first and removes the version', (tester) async {
    await openVersion(tester);
    await tapVisible(tester, find.text('Delete this version'));
    expect(find.text('Delete version 1?'), findsOneWidget);
    await tester.tap(find.text('Delete'));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await pumpUntilFound(tester, find.text('Version deleted'));
    final history = await tester.runAsync(
      () => container.read(itemRepositoryProvider).history(gmailId),
    );
    expect(history, isEmpty);
  });

  testWidgets('"Clear history" in the item menu asks first', (tester) async {
    await open(
      tester,
      AppRoutes.itemDetail(gmailId),
      find.text('Move to trash'),
    );
    // Wait until the history count has loaded (the menu item is enabled).
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tapVisible(tester, find.byTooltip('More'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Clear history'));
    await tester.pumpAndSettle();
    expect(find.text('Clear history?'), findsOneWidget);
    await tester.tap(find.text('Clear history').last);
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await pumpUntilFound(tester, find.text('History cleared'));
    final history = await tester.runAsync(
      () => container.read(itemRepositoryProvider).history(gmailId),
    );
    expect(history, isEmpty);
  });

  testWidgets('history needs an unlocked vault', (tester) async {
    await open(
      tester,
      AppRoutes.itemHistory(gmailId),
      find.text('Version history'),
    );
    container.read(vaultControllerProvider.notifier).lock();
    await pumpUntilFound(tester, find.text('Unlock vault'));
    expect(find.text('Version history'), findsNothing);
  });

  test('password health ignores history', () async {
    // The weak password exists only in the (older) version.
    final overview = await container.read(vaultOverviewProvider.future);
    expect(overview.weakItemIds, isEmpty);
  });
}
