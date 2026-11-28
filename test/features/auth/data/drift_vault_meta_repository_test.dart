import 'dart:typed_data';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sodium/sodium_sumo.dart';

import 'package:arken/core/crypto/crypto.dart';
import 'package:arken/core/database/meta_database.dart';
import 'package:arken/features/auth/data/drift_vault_meta_repository.dart';
import 'package:arken/features/auth/domain/vault_meta.dart';

void main() {
  late SodiumSumo sodium;
  late MetaDatabase db;
  late DriftVaultMetaRepository repo;

  setUpAll(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    sodium = await SodiumSumoInit.init();
  });

  setUp(() {
    db = MetaDatabase(NativeDatabase.memory());
    repo = DriftVaultMetaRepository(db);
  });

  tearDown(() => db.close());

  VaultMeta sampleMeta() {
    final keys = VaultKeyManager(sodium);
    final vaultKey = keys.generateVaultKey();
    return VaultMeta(
      vaultId: 'abc123',
      kdfSalt: sodium.randombytes.buf(16),
      kdfParams: KdfParams.moderate,
      wrappedByMaster: keys.wrapWithMasterKey(
        vaultKey: vaultKey,
        masterKey: sodium.secureRandom(32),
      ),
      wrappedByRecovery: keys.wrapWithRecoveryKey(
        vaultKey: vaultKey,
        recoveryKey: RecoveryKey.generate(sodium),
      ),
      createdAt: DateTime.utc(2026, 11, 28, 10, 30),
    );
  }

  test('load returns null when no vault exists', () async {
    expect(await repo.load(), isNull);
  });

  test('create then load round-trips every field', () async {
    final meta = sampleMeta();
    await repo.create(meta);
    final loaded = (await repo.load())!;

    expect(loaded.vaultId, meta.vaultId);
    expect(loaded.kdfSalt, meta.kdfSalt);
    expect(loaded.kdfParams, meta.kdfParams);
    expect(loaded.wrappedByMaster.toBytes(), meta.wrappedByMaster.toBytes());
    expect(
      loaded.wrappedByRecovery.toBytes(),
      meta.wrappedByRecovery.toBytes(),
    );
    expect(loaded.createdAt.isAtSameMomentAs(meta.createdAt), isTrue);
    expect(loaded.biometricsEnabled, isFalse);
  });

  test('refuses to overwrite an existing vault', () async {
    await repo.create(sampleMeta());
    expect(() => repo.create(sampleMeta()), throwsStateError);
  });

  test('setBiometricsEnabled toggles the flag only', () async {
    final meta = sampleMeta();
    await repo.create(meta);
    await repo.setBiometricsEnabled(enabled: true);
    expect((await repo.load())!.biometricsEnabled, isTrue);
    await repo.setBiometricsEnabled(enabled: false);
    final loaded = (await repo.load())!;
    expect(loaded.biometricsEnabled, isFalse);
    expect(loaded.wrappedByMaster.toBytes(), meta.wrappedByMaster.toBytes());
  });

  test('stores only wrapped keys, never raw key material', () async {
    final keys = VaultKeyManager(sodium);
    final vaultKey = keys.generateVaultKey();
    final raw = vaultKey.extractBytes();
    final meta = VaultMeta(
      vaultId: 'v',
      kdfSalt: sodium.randombytes.buf(16),
      kdfParams: KdfParams.interactive,
      wrappedByMaster: keys.wrapWithMasterKey(
        vaultKey: vaultKey,
        masterKey: sodium.secureRandom(32),
      ),
      wrappedByRecovery: keys.wrapWithRecoveryKey(
        vaultKey: vaultKey,
        recoveryKey: RecoveryKey.generate(sodium),
      ),
      createdAt: DateTime.now().toUtc(),
    );
    await repo.create(meta);

    final rows = await db.customSelect('SELECT * FROM vault_meta').get();
    for (final value in rows.single.data.values) {
      if (value is Uint8List) {
        expect(_contains(value, raw), isFalse);
      }
    }
  });

  test('rejects tampered KDF params on load', () async {
    await repo.create(sampleMeta());
    await db.customStatement(
      'UPDATE vault_meta SET kdf_params = '
      "'{\"alg\":\"argon2id13\",\"ops\":1,\"mem\":8192}'",
    );
    expect(repo.load(), throwsA(isA<CryptoFormatException>()));
  });
}

bool _contains(Uint8List haystack, Uint8List needle) {
  outer:
  for (var i = 0; i + needle.length <= haystack.length; i++) {
    for (var j = 0; j < needle.length; j++) {
      if (haystack[i + j] != needle[j]) continue outer;
    }
    return true;
  }
  return false;
}
