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
    // Previewed and confirmed before it is encrypted.
    await pumpUntilFound(tester, find.text('Attach this file?'));
    await tester.tap(find.text('Attach file'));
    await pumpUntilFound(tester, find.text('Attachments · 1'));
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
        find.textContaining('attached when you save'),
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

  group('preview before saving', () {
    testWidgets('the attach sheet previews files; cancel stores nothing', (
      tester,
    ) async {
      await openPassport(tester);
      env.picker
        ..add('passport_photo.png', _png)
        ..add('wrong.png', _png);
      await tapVisible(tester, find.text('Add file'));
      await pumpUntilFound(tester, find.text('Attach 2 files?'));
      expect(find.textContaining('Tap to preview'), findsNWidgets(2));

      // Remove one, preview the other.
      await tester.tap(find.byTooltip('Remove wrong.png'));
      await tester.pump();
      expect(find.text('Attach this file?'), findsOneWidget);
      await tester.tap(find.text('passport_photo.png'));
      await pumpUntilFound(tester, find.byType(InteractiveViewer));
      expect(find.textContaining('Not saved yet'), findsOneWidget);
      final image = tester.widget<Image>(
        find.descendant(
          of: find.byType(InteractiveViewer),
          matching: find.byType(Image),
        ),
      );
      expect((image.image as MemoryImage).bytes, _png);
      await tester.tap(find.byTooltip('Close preview'));
      await pumpUntilFound(tester, find.text('Attach file'));

      await tester.tap(find.text('Cancel'));
      await pumpUntilFound(tester, find.text('Attachments'));
      expect(await stored(tester, passportId), isEmpty);
      expect(env.picker.cleanups, 1, reason: 'picker copies wiped');
    });

    testWidgets('the new-item form previews a picked file', (tester) async {
      await pumpArkenApp(tester, env, container: container);
      await pumpUntilFound(tester, find.text('Categories'));
      await tapVisible(tester, find.bySemanticsLabel('Add item'));
      await pumpUntilFound(tester, find.text('New item'));
      env.picker.add('id_card.png', _png);
      await tapVisible(tester, find.text('Attach file, photo or scan'));
      await pumpUntilFound(tester, find.text('id_card.png'));
      await tapVisible(tester, find.text('id_card.png'));
      await pumpUntilFound(tester, find.byType(InteractiveViewer));
      expect(find.textContaining('Not saved yet'), findsOneWidget);
      await tester.tap(find.byTooltip('Close preview'));
      await pumpUntilFound(tester, find.text('Save to vault'));
      // Still pending, nothing stored yet.
      expect(find.text('id_card.png'), findsOneWidget);
    });

    testWidgets('a preview closes when the vault locks', (tester) async {
      await openPassport(tester);
      env.picker.add('passport_photo.png', _png);
      await tapVisible(tester, find.text('Add file'));
      await pumpUntilFound(tester, find.text('Attach this file?'));
      await tester.tap(find.text('passport_photo.png'));
      await pumpUntilFound(tester, find.byType(InteractiveViewer));
      container.read(vaultControllerProvider.notifier).lock();
      await pumpUntilFound(tester, find.text('Unlock vault'));
      expect(find.byType(InteractiveViewer), findsNothing);
      expect(find.text('Attach this file?'), findsNothing);
    });
  });

  group('download and share', () {
    Future<void> openViewer(WidgetTester tester) async {
      await openPassport(tester);
      await attachPng(tester);
      await tapVisible(tester, find.text('passport_photo.png'));
      await pumpUntilFound(tester, find.byTooltip('Save a copy'));
    }

    testWidgets('Save a copy warns, then saves the decrypted file', (
      tester,
    ) async {
      await openViewer(tester);
      await tester.tap(find.byTooltip('Save a copy'));
      await pumpUntilFound(tester, find.text('Save a copy?'));
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(env.attachmentExporter.saved, isEmpty);

      await tester.tap(find.byTooltip('Save a copy'));
      await pumpUntilFound(tester, find.text('Save a copy?'));
      await tester.tap(find.text('Save copy'));
      await pumpUntilFound(tester, find.text('Copy saved'));
      final (name, bytes) = env.attachmentExporter.saved.single;
      expect(name, 'passport_photo.png');
      expect(bytes, _png);
    });

    testWidgets('Share warns, then shares the file with its type', (
      tester,
    ) async {
      await openViewer(tester);
      await tester.tap(find.byTooltip('Share'));
      await pumpUntilFound(tester, find.text('Share this file?'));
      await tester.tap(find.widgetWithText(TextButton, 'Share'));
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();
      final (name, mime, bytes) = env.attachmentExporter.shared.single;
      expect(name, 'passport_photo.png');
      expect(mime, 'image/png');
      expect(bytes, _png);

      // Old share copies are swept when the vault locks.
      final before = env.attachmentExporter.sweeps;
      container.read(vaultControllerProvider.notifier).lock();
      await tester.pump();
      expect(env.attachmentExporter.sweeps, before + 1);
    });
  });
}
