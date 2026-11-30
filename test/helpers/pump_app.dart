import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:arken/app.dart';
import 'package:arken/core/providers/no_retry.dart';
import 'package:arken/features/auth/domain/vault_meta.dart';

import 'test_env.dart';

/// Pumps the whole app on a phone-sized screen and returns its container.
Future<ProviderContainer> pumpArkenApp(
  WidgetTester tester,
  TestEnv env, {
  VaultMeta? meta,
  ProviderContainer? container,

  /// Logical window size; a phone by default.
  Size size = const Size(390, 900),
}) async {
  tester.view
    ..physicalSize = size * 3
    ..devicePixelRatio = 3;
  addTearDown(tester.view.reset);

  final c =
      container ??
      ProviderContainer(
        retry: noRetry,
        overrides: env.overrides(meta: meta),
      );
  if (container == null) addTearDown(c.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(container: c, child: const ArkenApp()),
  );
  // Unlocked screens show spinners while the database loads, which never
  // "settle"; callers wait with pumpUntilFound instead.
  if (container == null) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
  return c;
}

/// Lets real async work (isolates, database) run until [finder] appears.
Future<void> pumpUntilFound(
  WidgetTester tester,
  Finder finder, {
  Duration timeout = const Duration(seconds: 20),
}) async {
  final end = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(end)) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    // Advance fake time too, so animations (dialogs, route changes) finish.
    await tester.pump(const Duration(milliseconds: 50));
    if (finder.evaluate().isNotEmpty) {
      // Not pumpAndSettle: screens may still show a progress spinner.
      // Step frames until page transitions have finished.
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      return;
    }
  }
  throw TestFailure('Timed out waiting for $finder');
}

/// Whether the button containing [label] is enabled.
bool isButtonEnabled(WidgetTester tester, String label) {
  final button = tester.widget<ButtonStyleButton>(
    find.ancestor(
      of: find.text(label),
      matching: find.bySubtype<ButtonStyleButton>(),
    ),
  );
  return button.onPressed != null;
}

/// Scrolls [finder] into view, then taps it.
Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  // Lazily built lists don't create far-away children: scroll to them.
  if (finder.evaluate().isEmpty) {
    final views = find.byWidgetPredicate(
      (w) => w is ScrollView && w.scrollDirection == Axis.vertical,
    );
    final count = views.evaluate().length;
    for (var i = count - 1; i >= 0; i--) {
      if (finder.evaluate().isNotEmpty) break;
      final scrollable = find
          .descendant(of: views.at(i), matching: find.byType(Scrollable))
          .first;
      try {
        await tester.scrollUntilVisible(
          finder,
          200,
          scrollable: scrollable,
          maxScrolls: 40,
        );
      } on StateError {
        // Not in this list; try the next one.
      }
    }
  }
  await tester.ensureVisible(finder);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(finder);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}
