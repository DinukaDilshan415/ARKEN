import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:arken/core/router/app_router.dart';
import 'package:arken/core/router/app_routes.dart';
import 'package:arken/core/theme/arken_palettes.dart';
import 'package:arken/core/theme/arken_shapes.dart';
import 'package:arken/core/theme/palette_controller.dart';
import 'package:arken/core/theme/theme_mode_controller.dart';
import 'package:arken/features/settings/presentation/widgets/theme_picker.dart';

import '../../helpers/pump_app.dart';
import '../../helpers/test_env.dart';

void main() {
  group('PaletteNotifier', () {
    Future<ProviderContainer> containerWith(Map<String, Object> saved) async {
      SharedPreferences.setMockInitialValues(saved);
      final prefs = await SharedPreferences.getInstance();
      final c = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(c.dispose);
      return c;
    }

    test('defaults to Emerald Vault', () async {
      final c = await containerWith({});
      expect(c.read(paletteProvider), ArkenPalette.emeraldVault);
    });

    test('loads the saved palette', () async {
      for (final p in ArkenPalette.values) {
        final c = await containerWith({'theme_palette': p.name});
        expect(c.read(paletteProvider), p);
      }
    });

    test('unknown saved values fall back to Emerald Vault', () async {
      final c = await containerWith({'theme_palette': 'sepia'});
      expect(c.read(paletteProvider), ArkenPalette.emeraldVault);
    });

    test('select updates state and persists', () async {
      final c = await containerWith({});
      await c.read(paletteProvider.notifier).select(ArkenPalette.midnightBlue);
      expect(c.read(paletteProvider), ArkenPalette.midnightBlue);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('theme_palette'), 'midnightBlue');
    });
  });

  group('app', () {
    late TestEnv env;
    tearDown(() => env.dispose());

    testWidgets('starts with the saved palette and its shapes', (tester) async {
      env = await tester.runAsync(
        () => TestEnv.create(preferences: {'theme_palette': 'midnightBlue'}),
      ) as TestEnv;
      await pumpArkenApp(tester, env);
      final theme = Theme.of(
        tester.element(find.text('Choose your master password')),
      );
      expect(theme.colorScheme.primary, const Color(0xFF2563EB));
      expect(theme.extension<ArkenShapes>(), ArkenShapes.midnight);
    });
  });

  group('Settings › Theme picker', () {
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
      container.read(appRouterProvider).go(AppRoutes.settings);
      await pumpUntilFound(tester, find.text('APPEARANCE'));
    }

    ThemeData theme(WidgetTester tester) =>
        Theme.of(tester.element(find.text('APPEARANCE')));

    bool isSelected(WidgetTester tester, ArkenPalette p) => tester
        .widget<PalettePreviewCard>(
          find.byWidgetPredicate(
            (w) => w is PalettePreviewCard && w.palette == p,
          ),
        )
        .selected;

    testWidgets('shows both palettes with Emerald Vault selected', (
      tester,
    ) async {
      await openSettings(tester);
      expect(find.byType(PalettePreviewCard), findsNWidgets(2));
      expect(find.text('Midnight Blue'), findsOneWidget);
      expect(find.text('Emerald Vault'), findsOneWidget);
      expect(isSelected(tester, ArkenPalette.emeraldVault), isTrue);
      expect(isSelected(tester, ArkenPalette.midnightBlue), isFalse);
      expect(theme(tester).colorScheme.primary, const Color(0xFF0F766E));
      expect(theme(tester).extension<ArkenShapes>()!.pill, isTrue);
      // The mode control sits under the cards.
      expect(find.byType(SegmentedButton<ThemeMode>), findsOneWidget);
    });

    testWidgets('choosing Midnight Blue restyles the app and is saved', (
      tester,
    ) async {
      await openSettings(tester);
      await tapVisible(tester, find.text('Midnight Blue'));
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();

      expect(isSelected(tester, ArkenPalette.midnightBlue), isTrue);
      expect(theme(tester).colorScheme.primary, const Color(0xFF2563EB));
      expect(theme(tester).colorScheme.surface, const Color(0xFF0B0F14));
      expect(theme(tester).extension<ArkenShapes>(), ArkenShapes.midnight);
      expect(env.prefs.getString('theme_palette'), 'midnightBlue');
      expect(container.read(paletteProvider), ArkenPalette.midnightBlue);
    });

    testWidgets('palette and mode combine', (tester) async {
      await openSettings(tester);
      await tapVisible(tester, find.text('Light'));
      await tester.pumpAndSettle();
      expect(theme(tester).colorScheme.surface, const Color(0xFFF6F4EE));

      await tapVisible(tester, find.text('Midnight Blue'));
      await tester.pumpAndSettle();
      expect(theme(tester).colorScheme.surface, const Color(0xFFF8FAFC));
      expect(env.prefs.getString('theme_mode'), 'light');
    });
  });
}
