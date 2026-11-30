import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:arken/core/router/app_router.dart';
import 'package:arken/core/router/app_routes.dart';
import 'package:arken/features/auth/presentation/controllers/vault_controller.dart';
import 'package:arken/features/items/data/attachment_picker.dart';
import 'package:arken/features/items/data/item_providers.dart';
import 'package:arken/features/items/domain/attachment.dart';
import 'package:arken/features/items/domain/vault_item.dart';

import '../../../helpers/pump_app.dart';
import '../../../helpers/test_env.dart';

/// A valid 1×1 PNG.
final _png = base64.decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA'
  '60e6kgAAAABJRU5ErkJggg==',
);

void main() {
  late TestEnv env;
  late ProviderContainer container;
  late String passportId;

  setUp(() async {
    env = await TestEnv.create();
    container = await env.unlockedWith([
      (
        'identity',
        const ItemContent(
          title: 'Passport',
          fields: {'documentNumber': 'N1234567'},
        ),
      ),
    ]);
    passportId =
        (await container.read(itemRepositoryProvider).getAll()).single.id;
  });
  tearDown(() => env.dispose());

  Future<List<Attachment>> stored(WidgetTester tester, String itemId) async =>
      (await tester.runAsync(
        () => container.read(attachmentRepositoryProvider).listForItem(itemId),
      ))!;

  Future<void> openPassport(WidgetTester tester) async {
    await pumpArkenApp(tester, env, container: container);
    await pumpUntilFound(tester, find.text('Categories'));
    unawaited(
      container
          .read(appRouterProvider)
          .push<void>(AppRoutes.itemDetail(passportId)),
    );
    await pumpUntilFound(tester, find.text('Add file'));
  }

  Future<void> attachPng(WidgetTester tester) async {
    env.picker.add('passport_photo.png', _png);
    await tapVisible(tester, find.text('Add file'));
    await pumpUntilFound(tester, find.text('passport_photo.png'));
  }

  group('item detail', () {
    testWidgets('shows an empty attachments section', (tester) async {
      await openPassport(tester);
      expect(find.text('Attachments'), findsOneWidget);
      expect(find.textContaining('encrypted and stored only'), findsOneWidget);
    });

    testWidgets('add file encrypts, lists it and wipes picker copies', (
      tester,
    ) async {
      await openPassport(tester);
      await attachPng(tester);
      expect(find.text('Attachments · 1'), findsOneWidget);
      expect(find.text('Image · ${_png.length} B'), findsOneWidget);
      expect(env.picker.cleanups, 1);

      final list = await stored(tester, passportId);
      expect(list.single.name, 'passport_photo.png');
      expect(list.single.mimeType, 'image/png');
      final bytes = await tester.runAsync(
        () => container.read(attachmentRepositoryProvider).open(list.single.id),
      );
      expect(bytes, _png);
    });

    testWidgets('cancelled picker changes nothing', (tester) async {
      await openPassport(tester);
      await tapVisible(tester, find.text('Add file'));
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump();
      expect(find.text('Attachments'), findsOneWidget);
      expect(await stored(tester, passportId), isEmpty);
    });
  });

  group('viewer', () {
    testWidgets('opens the decrypted image', (tester) async {
      await openPassport(tester);
      await attachPng(tester);
      await tapVisible(tester, find.text('passport_photo.png'));
      await pumpUntilFound(tester, find.byType(InteractiveViewer));
      expect(find.byTooltip('Delete attachment'), findsOneWidget);
      final image = tester.widget<Image>(find.byType(Image));
      expect((image.image as MemoryImage).bytes, _png);
    });

    testWidgets('delete asks first, then removes it', (tester) async {
      await openPassport(tester);
      await attachPng(tester);
      await tapVisible(tester, find.text('passport_photo.png'));
      await pumpUntilFound(tester, find.byType(InteractiveViewer));

      await tapVisible(tester, find.byTooltip('Delete attachment'));
      await pumpUntilFound(tester, find.text('Delete attachment?'));
      await tester.tap(find.text('Delete'));
      await pumpUntilFound(tester, find.text('Attachments'));
      expect(find.text('passport_photo.png'), findsNothing);
      expect(await stored(tester, passportId), isEmpty);
    });

    testWidgets('tampered file shows an error, not garbage', (tester) async {
      await openPassport(tester);
      await attachPng(tester);
      final id = (await stored(tester, passportId)).single.id;
      final vaultId = container.read(vaultControllerProvider).meta!.vaultId;
      await tester.runAsync(() async {
        final file = File('${env.directory.path}/attachments/$vaultId/$id.bin');
        final bytes = await file.readAsBytes();
        bytes[bytes.length - 5] ^= 1;
        await file.writeAsBytes(bytes);
      });
      await tapVisible(tester, find.text('passport_photo.png'));
      await pumpUntilFound(tester, find.textContaining('damaged'));
    });

    testWidgets('locking leaves the viewer', (tester) async {
      await openPassport(tester);
      await attachPng(tester);
      await tapVisible(tester, find.text('passport_photo.png'));
      await pumpUntilFound(tester, find.byType(InteractiveViewer));
      container.read(vaultControllerProvider.notifier).lock();
      await pumpUntilFound(tester, find.text('Unlock vault'));
      expect(find.byType(InteractiveViewer), findsNothing);
    });
  });

  group('add item form', () {
    testWidgets('picked files are attached on save', (tester) async {
      await pumpArkenApp(tester, env, container: container);
      await pumpUntilFound(tester, find.text('Categories'));
      await tapVisible(tester, find.bySemanticsLabel('Add item'));
      await pumpUntilFound(tester, find.text('New item'));
      await tester.enterText(find.byType(TextField).first, 'Insurance');

      env.picker
        ..add('policy.pdf', utf8.encode('%PDF-1.7 policy'))
        ..add('wrong.png', _png);
      await tapVisible(tester, find.text('Attach file, photo or scan'));
      await pumpUntilFound(tester, find.text('policy.pdf'));
      await tester.scrollUntilVisible(
        find.text('Encrypted and attached when you save.'),
        200,
        scrollable: find.byType(Scrollable).last,
      );

      await tapVisible(tester, find.byTooltip('Remove wrong.png'));
      expect(find.text('wrong.png'), findsNothing);

      await tapVisible(tester, find.text('Save to vault'));
      await pumpUntilFound(tester, find.text('Attachments · 1'));
      expect(find.text('policy.pdf'), findsOneWidget);
      expect(find.textContaining('PDF ·'), findsOneWidget);
    });

    testWidgets('files over the size limit are refused', (tester) async {
      await pumpArkenApp(tester, env, container: container);
      await pumpUntilFound(tester, find.text('Categories'));
      await tapVisible(tester, find.bySemanticsLabel('Add item'));
      await pumpUntilFound(tester, find.text('New item'));

      env.picker.queue.add(
        PickedAttachment(
          name: 'huge.pdf',
          size: maxAttachmentBytes + 1,
          openRead: () => const Stream.empty(),
        ),
      );
      await tapVisible(tester, find.text('Attach file, photo or scan'));
      await pumpUntilFound(tester, find.textContaining('Too large'));
      expect(find.text('huge.pdf'), findsNothing);
    });
  });
}
