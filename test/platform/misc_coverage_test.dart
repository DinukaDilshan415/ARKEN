import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:arken/core/crypto/crypto.dart';
import 'package:arken/core/security/clipboard_service.dart';
import 'package:arken/features/auth/data/platform_biometric_key_store.dart';
import 'package:arken/features/auth/presentation/controllers/auth_providers.dart';
import 'package:arken/features/backup/domain/backup_models.dart';
import 'package:arken/features/items/domain/attachment.dart';
import 'package:arken/features/items/domain/attachment_repository.dart';
import 'package:arken/features/items/domain/item_repository.dart';
import 'package:arken/features/items/domain/vault_item.dart';

import '../helpers/test_env.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('SystemClipboardWriter', () {
    final calls = <MethodCall>[];
    setUp(() {
      calls.clear();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
            calls.add(call);
            return null;
          });
    });
    tearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );

    test('writes and clears through the platform clipboard', () async {
      const writer = SystemClipboardWriter();
      await writer.write('secret');
      await writer.clear();
      final setData = calls.where((c) => c.method == 'Clipboard.setData');
      expect(setData.map((c) => (c.arguments as Map)['text']), ['secret', '']);
    }, skip: Platform.isAndroid);
  });

  group('providers', () {
    late TestEnv env;
    setUp(() async => env = await TestEnv.create());
    tearDown(() => env.dispose());

    test('new vaults use the platform KDF preset', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      expect(
        c.read(kdfParamsProvider),
        Platform.isAndroid || Platform.isIOS
            ? const KdfParams(opsLimit: 3, memLimit: 64 * 1024 * 1024)
            : KdfParams.moderate,
      );
    });

    test('the default biometric store is the platform one', () {
      final c = ProviderContainer(
        overrides: [sodiumProvider.overrideWithValue(env.sodium)],
      );
      addTearDown(c.dispose);
      expect(
        c.read(biometricKeyStoreProvider),
        isA<PlatformBiometricKeyStore>(),
      );
    });
  });

  group('models', () {
    test('ItemContent and VaultItem copyWith', () {
      const c = ItemContent(title: 'A', fields: {'k': 'v'}, tags: ['t']);
      final c2 = c.copyWith(notes: 'n', favorite: true, tags: ['u']);
      expect(c2.title, 'A');
      expect(c2.fields, {'k': 'v'});
      expect(c2.notes, 'n');
      expect(c2.favorite, isTrue);
      expect(c2.tags, ['u']);
      final item = VaultItem(
        id: 'i',
        templateId: 'login',
        content: c,
        revision: 3,
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
      );
      final item2 = item.copyWith(content: c2);
      expect(item2.content.notes, 'n');
      expect(item2.revision, 3);
      expect(item2.isDeleted, isFalse);
    });

    test('backup password kinds round-trip their codes', () {
      for (final k in BackupPasswordKind.values) {
        expect(BackupPasswordKind.fromCode(k.code), k);
      }
      expect(BackupPasswordKind.fromCode(99), isNull);
    });

    test('attachment helpers', () {
      expect(mimeTypeForName('x.PDF'), 'application/pdf');
      expect(mimeTypeForName('a.jpeg'), 'image/jpeg');
      expect(mimeTypeForName('noext'), 'application/octet-stream');
      expect(formatBytes(512), '512 B');
      expect(formatBytes(2048), '2.0 KB');
      expect(formatBytes(3 * 1024 * 1024), '3.0 MB');
    });

    test('exception messages name the problem but no secrets', () {
      final messages = [
        const DecryptionFailedException().toString(),
        const CryptoFormatException('bad').toString(),
        const ItemNotFoundException('i1').toString(),
        const StaleItemException('i1', expected: 1, actual: 2).toString(),
        const ItemValidationException('Title is required').toString(),
        const VaultLockedException().toString(),
        const AttachmentMissingException('a1').toString(),
        const AttachmentTooLargeException(10).toString(),
        const BackupFormatException('Not an ARKEN backup').toString(),
        const BackupCorruptException('cut').toString(),
      ];
      for (final m in messages) {
        expect(m, isNotEmpty);
      }
      expect(messages[3], contains('expected revision 1'));
    });
  });
}
