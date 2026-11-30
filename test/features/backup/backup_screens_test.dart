import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:arken/core/router/app_router.dart';
import 'package:arken/core/router/app_routes.dart';
import 'package:arken/features/auth/presentation/controllers/vault_controller.dart';
import 'package:arken/features/backup/data/backup_service.dart';
import 'package:arken/features/backup/domain/backup_models.dart';
import 'package:arken/features/items/data/item_providers.dart';
import 'package:arken/features/items/domain/vault_item.dart';
import 'package:arken/features/settings/presentation/controllers/settings_controller.dart';

import '../../helpers/pump_app.dart';
import '../../helpers/test_env.dart';

const _master = 'Coffee at 7am, always!';
const _backupPw = 'Separate backup pass 42!';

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
          fields: {'username': 'kasun', 'password': 'Pw-1'},
        ),
      ),
      (
        'identity',
        const ItemContent(
          title: 'Passport',
          fields: {'documentNumber': 'N1234567'},
        ),
      ),
    ], password: _master);
  });
  tearDown(() => env.dispose());

  Future<void> open(WidgetTester tester, String route, String marker) async {
    await pumpArkenApp(tester, env, container: container);
    await pumpUntilFound(tester, find.text('Categories'));
    unawaited(container.read(appRouterProvider).push<void>(route));
    await pumpUntilFound(tester, find.text(marker));
  }

  List<File> exported() => env.exports.existsSync()
      ? env.exports.listSync().whereType<File>().toList()
      : const [];

  group('Backup screen', () {
    testWidgets('shows stats, never-backed-up badge and options', (
      tester,
    ) async {
      await open(tester, AppRoutes.backup, 'Backup & restore');
      await pumpUntilFound(tester, find.text('items'));
      expect(find.text('Never'), findsOneWidget);
      expect(find.text('2'), findsOneWidget); // items
      expect(find.text('0'), findsOneWidget); // files
      expect(find.text('My master password'), findsOneWidget);
      expect(find.text('A separate backup password'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.textContaining('not even ARKEN'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.textContaining('not even ARKEN'), findsOneWidget);
      expect(find.text('Create encrypted backup'), findsOneWidget);
      expect(find.text('Restore from a .arken file'), findsOneWidget);
    });

    testWidgets('separate password must be strong and confirmed', (
      tester,
    ) async {
      await open(tester, AppRoutes.backup, 'Backup & restore');
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), 'short');
      await tester.enterText(fields.at(1), 'short');
      await tapVisible(tester, find.text('Create encrypted backup'));
      expect(find.text('Use at least 12 characters'), findsOneWidget);

      await tester.enterText(fields.at(0), _backupPw);
      await tester.enterText(fields.at(1), '${_backupPw}x');
      await tapVisible(tester, find.text('Create encrypted backup'));
      expect(find.text('Passwords don’t match'), findsOneWidget);
      expect(exported(), isEmpty);
    });

    testWidgets('creates an encrypted backup and updates "last backup"', (
      tester,
    ) async {
      await open(tester, AppRoutes.backup, 'Backup & restore');
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), _backupPw);
      await tester.enterText(fields.at(1), _backupPw);
      await tapVisible(tester, find.text('Create encrypted backup'));
      await pumpUntilFound(tester, find.textContaining('Backup saved'));

      final files = exported();
      expect(files, hasLength(1));
      expect(files.single.path, endsWith('.arken'));
      expect(find.text('Today'), findsOneWidget);
      expect(
        container.read(settingsControllerProvider).lastBackupAt,
        isNotNull,
      );
    });

    testWidgets('master-password backup rejects a wrong password', (
      tester,
    ) async {
      await open(tester, AppRoutes.backup, 'Backup & restore');
      await tapVisible(tester, find.text('My master password'));
      await tester.enterText(find.byType(TextField).first, 'wrong master');
      await tapVisible(tester, find.text('Create encrypted backup'));
      await pumpUntilFound(tester, find.text('Incorrect master password'));
      expect(exported(), isEmpty);
    });

    testWidgets('opens the restore screen', (tester) async {
      await open(tester, AppRoutes.backup, 'Backup & restore');
      await tapVisible(tester, find.text('Restore from a .arken file'));
      await pumpUntilFound(tester, find.text('Restore backup'));
    });
  });

  group('Restore screen', () {
    late File backup;

    setUp(() async {
      final result = await container
          .read(backupServiceProvider)
          .export(
            kind: BackupPasswordKind.separate,
            password: _backupPw,
            destination: FolderDestination(env.exports),
          );
      backup = File('${env.exports.path}/${result!.fileName}');
      // Change the vault after the backup so the restore is observable.
      await container
          .read(itemRepositoryProvider)
          .create(
            templateId: 'note',
            content: const ItemContent(title: 'Made after the backup'),
          );
    });

    Future<void> chooseBackup(WidgetTester tester, File file) async {
      env.backupPicker.next = file;
      await tapVisible(tester, find.text('Choose'));
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump();
    }

    testWidgets('rejects a file that is not a backup', (tester) async {
      await open(tester, AppRoutes.restore, 'Restore backup');
      final notBackup = File('${env.directory.path}/photo.jpg')
        ..writeAsBytesSync(List.filled(64, 1));
      await chooseBackup(tester, notBackup);
      await pumpUntilFound(tester, find.text('Not an ARKEN backup'));
      expect(find.text('Backup password'), findsNothing);
    });

    testWidgets('wrong password, then verify, then Replace', (tester) async {
      await open(tester, AppRoutes.restore, 'Restore backup');
      expect(find.text('No file selected'), findsOneWidget);
      await chooseBackup(tester, backup);
      await pumpUntilFound(tester, find.text('Backup password'));
      expect(find.text(backup.uri.pathSegments.last), findsOneWidget);
      expect(find.text('Change'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'not the password');
      await tapVisible(tester, find.text('Verify backup'));
      await pumpUntilFound(tester, find.text('Wrong password'));
      expect(find.text('Backup verified'), findsNothing);

      await tester.enterText(find.byType(TextField), _backupPw);
      await tapVisible(tester, find.text('Verify backup'));
      await pumpUntilFound(tester, find.text('Backup verified'));
      expect(find.text('2 items · 0 documents · 2 categories'), findsOneWidget);
      expect(find.textContaining('Created '), findsOneWidget);
      expect(find.text('Merge with this vault'), findsOneWidget);
      expect(find.text('Restore 2 items'), findsOneWidget);

      await tapVisible(tester, find.text('Replace everything'));
      await tapVisible(tester, find.text('Restore 2 items'));
      await pumpUntilFound(tester, find.text('Replace everything?'));
      await tester.tap(find.text('Replace'));
      await pumpUntilFound(tester, find.text('Categories'));

      final items = (await tester.runAsync(
        () => container.read(itemRepositoryProvider).getAll(),
      ))!;
      expect(items.map((i) => i.title).toSet(), {'Gmail', 'Passport'});
      expect(env.backupPicker.cleanups, 1);
    });

    testWidgets('Merge keeps items made after the backup', (tester) async {
      await open(tester, AppRoutes.restore, 'Restore backup');
      await chooseBackup(tester, backup);
      await pumpUntilFound(tester, find.text('Backup password'));
      await tester.enterText(find.byType(TextField), _backupPw);
      await tapVisible(tester, find.text('Verify backup'));
      await pumpUntilFound(tester, find.text('Backup verified'));
      await tapVisible(tester, find.text('Restore 2 items'));
      await pumpUntilFound(tester, find.text('Categories'));

      final items = (await tester.runAsync(
        () => container.read(itemRepositoryProvider).getAll(),
      ))!;
      expect(items.map((i) => i.title).toSet(), {
        'Gmail',
        'Passport',
        'Made after the backup',
      });
    });

    testWidgets('a truncated backup is reported as damaged', (tester) async {
      final bytes = backup.readAsBytesSync();
      backup.writeAsBytesSync(bytes.sublist(0, bytes.length - 50));
      await open(tester, AppRoutes.restore, 'Restore backup');
      await chooseBackup(tester, backup);
      await pumpUntilFound(tester, find.text('Backup password'));
      await tester.enterText(find.byType(TextField), _backupPw);
      await tapVisible(tester, find.text('Verify backup'));
      await pumpUntilFound(
        tester,
        find.textContaining('damaged or incomplete'),
      );
      expect(find.text('Backup verified'), findsNothing);
      expect(find.text('Restore 2 items'), findsNothing);
    });
  });

  testWidgets('restore is not reachable while locked', (tester) async {
    await pumpArkenApp(tester, env, container: container);
    await pumpUntilFound(tester, find.text('Categories'));
    container.read(appRouterProvider).go(AppRoutes.restore);
    await pumpUntilFound(tester, find.text('Restore backup'));

    container.read(vaultControllerProvider.notifier).lock();
    await pumpUntilFound(tester, find.text('Unlock vault'));
    await tapVisible(tester, find.text('Restore backup'));
    await pumpUntilFound(
      tester,
      find.textContaining('Unlock your vault first'),
    );
  });
}
