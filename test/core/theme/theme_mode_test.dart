import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:arken/core/router/app_router.dart';
import 'package:arken/core/router/app_routes.dart';
import 'package:arken/core/theme/arken_palettes.dart';
import 'package:arken/core/theme/arken_theme.dart';
import 'package:arken/core/theme/theme_mode_controller.dart';

import '../../helpers/pump_app.dart';
import '../../helpers/test_env.dart';

void main() {
  group('ThemeModeNotifier', () {
    Future<ProviderContainer> containerWith(Map<String, Object> saved) async {
      SharedPreferences.setMockInitialValues(saved);
      final prefs = await SharedPreferences.getInstance();
      final c = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(c.dispose);
      return c;
    }

    test('defaults to dark', () async {
      final c = await containerWith({});
      expect(c.read(themeModeProvider), ThemeMode.dark);
    });

    test('loads the saved mode', () async {
      for (final mode in ThemeMode.values) {
        final c = await containerWith({'theme_mode': mode.name});
        expect(c.read(themeModeProvider), mode);
      }
    });

    test('unknown saved values fall back to dark', () async {
      final c = await containerWith({'theme_mode': 'sepia'});
      expect(c.read(themeModeProvider), ThemeMode.dark);
    });

    test('setMode updates state and persists', () async {
      final c = await containerWith({});
      await c.read(themeModeProvider.notifier).setMode(ThemeMode.light);
      expect(c.read(themeModeProvider), ThemeMode.light);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('theme_mode'), 'light');
    });
  });

  group('app', () {
    late TestEnv env;
    tearDown(() => env.dispose());

    testWidgets('starts in the saved mode', (tester) async {
      env = await tester.runAsync(
        () => TestEnv.create(preferences: {'theme_mode': 'light'}),
      ) as TestEnv;
      await pumpArkenApp(tester, env);
      final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(app.themeMode, ThemeMode.light);
      expect(
        Theme.of(tester.element(find.text('Choose your master password')))
            .brightness,
        Brightness.light,
      );
    });

    testWidgets('System follows the platform brightness', (tester) async {
      env = await tester.runAsync(
        () => TestEnv.create(preferences: {'theme_mode': 'system'}),
      ) as TestEnv;
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      await pumpArkenApp(tester, env);
      final context = tester.element(find.text('Choose your master password'));
      expect(Theme.of(context).brightness, Brightness.light);

      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      await tester.pumpAndSettle();
      expect(
        Theme.of(tester.element(find.text('Choose your master password')))
            .brightness,
        Brightness.dark,
      );
    });
  });

  group('Settings › Appearance', () {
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

    Brightness brightness(WidgetTester tester) =>
        Theme.of(tester.element(find.text('APPEARANCE'))).brightness;

    testWidgets('Dark is selected by default', (tester) async {
      await openSettings(tester);
      final button = tester.widget<SegmentedButton<ThemeMode>>(
        find.byType(SegmentedButton<ThemeMode>),
      );
      expect(button.selected, {ThemeMode.dark});
      expect(find.text('Always dark'), findsOneWidget);
      expect(brightness(tester), Brightness.dark);
    });

    testWidgets('switching to Light restyles the app and is saved', (
      tester,
    ) async {
      await openSettings(tester);
      await tapVisible(tester, find.text('Light'));
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();
      expect(brightness(tester), Brightness.light);
      expect(
        Theme.of(tester.element(find.text('APPEARANCE'))).colorScheme.surface,
        ArkenTheme.schemeFor(
          ArkenPalette.midnightBlue,
          Brightness.light,
        ).surface,
      );
      expect(env.prefs.getString('theme_mode'), 'light');
      expect(find.text('Always light'), findsOneWidget);

      await tapVisible(tester, find.text('System'));
      await tester.pumpAndSettle();
      expect(env.prefs.getString('theme_mode'), 'system');
      expect(find.text('Follows your device setting'), findsOneWidget);
    });
  });
}
