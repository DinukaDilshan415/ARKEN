// Runs the real app on a desktop device:
//
//   flutter test integration_test/windows_desktop_test.dart -d windows
//
// Uses the real native stack (libsodium, SQLCipher, Argon2id) but an
// isolated temporary data folder and an in-memory metadata database, so it
// never touches a real vault or the Windows credential store. Screenshots of
// each step are written to `<temp>/arken_windows_screenshots/`.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:arken/app.dart';
import 'package:arken/core/router/app_router.dart';
import 'package:arken/core/widgets/app_sidebar.dart';
import 'package:arken/features/auth/presentation/controllers/vault_controller.dart';
import 'package:arken/features/items/domain/vault_item.dart';
import 'package:arken/features/items/presentation/widgets/item_list_pane.dart';
import 'package:arken/features/items/presentation/widgets/vault_workspace.dart';

import '../test/helpers/pump_app.dart';
import '../test/helpers/test_env.dart';

final _shots = Directory(
  '${Directory.systemTemp.path}/arken_windows_screenshots',
);

Future<void> _screenshot(WidgetTester tester, String name) async {
  await tester.pump(const Duration(milliseconds: 300));
  final view = tester.binding.renderViews.first;
  final layer = view.debugLayer! as OffsetLayer;
  final image = await layer.toImage(view.paintBounds);
  final png = await image.toByteData(format: ui.ImageByteFormat.png);
  _shots.createSync(recursive: true);
  File('${_shots.path}/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  late TestEnv env;
  late ProviderContainer container;

  setUp(() async {
    env = await TestEnv.create();
    container = await env.unlockedWith([
      (
        'login',
        const ItemContent(
          title: 'Gmail',
          fields: {
            'username': 'kasun.perera@gmail.com',
            'password': 'vR7#qL2!mZ9x@Tc4',
            'website': 'mail.google.com',
          },
          notes: 'Recovery phone ends in 4521.',
        ),
      ),
      (
        'login',
        const ItemContent(
          title: 'GitHub',
          fields: {'username': 'kasunp', 'password': 'Gh7!pQ3zR8wT5yK2'},
        ),
      ),
      (
        'login',
        const ItemContent(
          title: 'Netflix',
          fields: {'username': 'family account', 'password': 'netflix1'},
        ),
      ),
      (
        'card',
        const ItemContent(
          title: 'Visa Platinum',
          fields: {'cardNumber': '4111 1111 1111 1111', 'expiry': '08/28'},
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
    ]);
  });
  tearDown(() => env.dispose());

  Finder inList(String text) =>
      find.descendant(of: find.byType(ItemListPane), matching: find.text(text));
  Finder inSidebar(String text) =>
      find.descendant(of: find.byType(AppSidebar), matching: find.text(text));

  testWidgets('three-pane desktop layout on Windows', (tester) async {
    // A typical laptop window, independent of the test runner's window.
    tester.view
      ..physicalSize = const Size(1440, 900)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const ArkenApp()),
    );
    await pumpUntilFound(tester, find.text('Categories'));
    expect(find.byType(AppSidebar), findsOneWidget);
    await _screenshot(tester, '1_overview');

    await tapVisible(tester, inSidebar('Passwords'));
    await pumpUntilFound(tester, find.text('Select an item'));
    expect(inList('Gmail'), findsOneWidget);
    await _screenshot(tester, '2_category');

    await tapVisible(tester, inList('Gmail'));
    await pumpUntilFound(tester, find.text('Move to trash'));
    expect(find.byType(VaultWorkspace), findsOneWidget);
    expect(inList('GitHub'), findsOneWidget); // list still visible
    await _screenshot(tester, '3_detail');

    await tapVisible(tester, find.text('Edit'));
    await pumpUntilFound(tester, find.text('Edit item'));
    await _screenshot(tester, '4_edit');
    await tapVisible(tester, find.byTooltip('Cancel'));
    await pumpUntilFound(tester, find.text('Move to trash'));

    // Compact sidebar.
    tester.view.physicalSize = const Size(960, 720);
    await tester.pump();
    await pumpUntilFound(tester, find.byTooltip('Passwords'));
    expect(inSidebar('Passwords'), findsNothing);
    await _screenshot(tester, '5_compact');

    // Phone width: the mobile layout takes over.
    tester.view.physicalSize = const Size(420, 900);
    await tester.pump();
    await pumpUntilFound(tester, find.byTooltip('Back'));
    expect(find.byType(AppSidebar), findsNothing);
    await _screenshot(tester, '6_phone');

    // Back to wide; lock from the sidebar.
    tester.view.physicalSize = const Size(1440, 900);
    await tester.pump();
    await pumpUntilFound(tester, inSidebar('Lock vault'));
    await tapVisible(tester, inSidebar('Lock vault'));
    await pumpUntilFound(tester, find.text('Unlock vault'));
    expect(container.read(vaultControllerProvider).isUnlocked, isFalse);
    expect(container.read(appRouterProvider).state.matchedLocation, '/unlock');

    // ignore: avoid_print
    print('Screenshots: ${_shots.path}');
  });
}
