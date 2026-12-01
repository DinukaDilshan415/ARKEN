import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:arken/core/router/app_router.dart';
import 'package:arken/core/router/app_routes.dart';
import 'package:arken/features/items/domain/item_category.dart';
import 'package:arken/features/items/presentation/controllers/categories_controller.dart';
import 'package:arken/features/items/presentation/controllers/items_controller.dart';
import 'package:arken/features/settings/presentation/controllers/settings_controller.dart';

import '../../../helpers/pump_app.dart';
import '../../../helpers/test_env.dart';

void main() {
  late TestEnv env;
  late ProviderContainer container;

  setUp(() async {
    env = await TestEnv.create();
    container = await env.unlockedWith([]);
  });
  tearDown(() => env.dispose());

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> openDashboard(WidgetTester tester) async {
    await pumpArkenApp(tester, env, container: container);
    await pumpUntilFound(tester, find.text('Categories'));
  }

  ItemCategory? custom(String name) => container
      .read(categoryCatalogProvider)
      .custom
      .where((c) => c.name == name)
      .firstOrNull;

  testWidgets('create a category from the dashboard and add an item to it', (
    tester,
  ) async {
    await openDashboard(tester);
    await tapVisible(tester, find.text('New category'));
    await pumpUntilFound(tester, find.text('Create category'));

    // Validation: a name is required.
    await tester.tap(find.text('Create category'));
    await tester.pump();
    expect(find.text('Give the category a name'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('category-name')),
      'Gaming',
    );
    await tapVisible(tester, find.byKey(const ValueKey('icon-games')));
    await tapVisible(tester, find.text('Add field'));
    await tester.enterText(
      find.byKey(const ValueKey('field-label-0')),
      'Gamer tag',
    );
    await tester.pump();
    await tester.tap(find.text('Create category'));
    await settle(tester);
    await pumpUntilFound(tester, find.text('Category created'));

    final gaming = custom('Gaming')!;
    expect(gaming.icon, 'games');

    // Back on the dashboard with its own tile.
    await pumpUntilFound(tester, find.text('Gaming'));
    await tapVisible(tester, find.text('Gaming'));
    await pumpUntilFound(tester, find.text('No gaming yet'));
    await tester.tap(find.byTooltip('Add to Gaming'));
    await pumpUntilFound(tester, find.text('Gamer tag'));
  });

  testWidgets('hiding a built-in category removes its dashboard tile', (
    tester,
  ) async {
    await openDashboard(tester);
    expect(find.text('Medical'), findsOneWidget);

    container.read(appRouterProvider).go(AppRoutes.settings);
    await pumpUntilFound(tester, find.text('APPEARANCE'));
    await tapVisible(tester, find.text('Categories'));
    await pumpUntilFound(tester, find.text('BUILT-IN'));

    final medicalSwitch = find.descendant(
      of: find.ancestor(
        of: find.text('Medical'),
        matching: find.byType(InkWell),
      ),
      matching: find.byType(Switch),
    );
    await tapVisible(tester, medicalSwitch);
    await settle(tester);
    expect(container.read(settingsControllerProvider).hiddenCategories, {
      'medical',
    });
    expect(find.textContaining('· Hidden'), findsOneWidget);

    container.read(appRouterProvider).go(AppRoutes.dashboard);
    await pumpUntilFound(tester, find.text('Passwords'));
    expect(find.text('Medical'), findsNothing);
  });

  testWidgets('edit a custom category, then delete it when empty', (
    tester,
  ) async {
    await tester.runAsync(
      () => container
          .read(categoriesControllerProvider)
          .create(name: 'Travel', icon: 'travel', fields: const []),
    );
    final travel = custom('Travel')!;
    await openDashboard(tester);
    container.read(appRouterProvider).go(AppRoutes.category(travel.id));
    await pumpUntilFound(tester, find.byTooltip('Edit category'));
    await tester.tap(find.byTooltip('Edit category'));
    await pumpUntilFound(tester, find.text('Save category'));

    await tester.enterText(
      find.byKey(const ValueKey('category-name')),
      'Trips',
    );
    await tester.pump();
    await tester.tap(find.text('Save category'));
    await settle(tester);
    await pumpUntilFound(tester, find.text('Category saved'));
    expect(custom('Trips'), isNotNull);
    // The list page shows the new name.
    await pumpUntilFound(tester, find.text('No trips yet'));
    // Let the toast go away so it doesn't cover the Delete button.
    await tester.pump(const Duration(seconds: 8));
    await tester.pump(const Duration(seconds: 1));

    await tester.tap(find.byTooltip('Edit category'));
    await pumpUntilFound(tester, find.text('Save category'));
    await tapVisible(tester, find.text('Delete category'));
    await settle(tester);
    await pumpUntilFound(tester, find.text('Delete “Trips”?'));
    await tester.tap(find.widgetWithText(TextButton, 'Delete'));
    await settle(tester);
    await pumpUntilFound(tester, find.text('Category deleted'));
    expect(custom('Trips'), isNull);
  });
}
