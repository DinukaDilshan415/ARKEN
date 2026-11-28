import 'dart:convert';

import 'package:arken/core/crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sodium/sodium_sumo.dart';

/// End-to-end: create vault -> store only non-secret/wrapped data ->
/// "restart" -> unlock with password or recovery key -> read items.
void main() {
  late SodiumSumo sodium;
  late KeyDerivation kdf;
  late VaultKeyManager keys;
  late ItemCipher cipher;

  setUpAll(() async {
    sodium = await SodiumSumoInit.init();
    kdf = KeyDerivation(sodium);
    keys = VaultKeyManager(sodium);
    cipher = ItemCipher(sodium);
  });

  test('create, lock, unlock with password or recovery key', () {
    const password = 'my long master passphrase';
    const params = KdfParams.interactive;

    // --- Create vault ---
    final salt = kdf.generateSalt();
    final masterKey = kdf.deriveMasterKey(
      password: password,
      salt: salt,
      params: params,
    );
    final vaultKey = keys.generateVaultKey();
    final recovery = RecoveryKey.generate(sodium);
    final shownToUser = recovery.toDisplayString();

    // Everything persisted is either public or encrypted.
    final stored = {
      'salt': base64.encode(salt),
      'kdf': params.toJson(),
      'wrappedByMaster': base64.encode(
        keys
            .wrapWithMasterKey(vaultKey: vaultKey, masterKey: masterKey)
            .toBytes(),
      ),
      'wrappedByRecovery': base64.encode(
        keys
            .wrapWithRecoveryKey(vaultKey: vaultKey, recoveryKey: recovery)
            .toBytes(),
      ),
      'item': base64.encode(
        cipher
            .encrypt(
              json: {'pin': '4321'},
              itemId: 'card-1',
              vaultKey: vaultKey,
            )
            .toBytes(),
      ),
    };
    final persisted = jsonEncode(stored);
    expect(persisted, isNot(contains(password)));
    expect(persisted, isNot(contains('4321')));

    // --- Lock: drop all keys ---
    masterKey.dispose();
    vaultKey.dispose();
    recovery.dispose();

    // --- Restart and unlock with the password ---
    final loaded = jsonDecode(persisted) as Map<String, Object?>;
    final item = EncryptedItem.fromBytes(
      base64.decode(loaded['item']! as String),
    );

    SecureKey unlockWithPassword(String pw) => keys.unwrapWithMasterKey(
      wrapped: WrappedKey.fromBytes(
        base64.decode(loaded['wrappedByMaster']! as String),
      ),
      masterKey: kdf.deriveMasterKey(
        password: pw,
        salt: base64.decode(loaded['salt']! as String),
        params: KdfParams.fromJson(loaded['kdf']! as Map<String, Object?>),
      ),
    );

    final unlocked = unlockWithPassword(password);
    expect(cipher.decrypt(item: item, itemId: 'card-1', vaultKey: unlocked), {
      'pin': '4321',
    });
    expect(
      () => unlockWithPassword('my long master passphrasE'),
      throwsA(isA<DecryptionFailedException>()),
    );

    // --- Forgot password: unlock with the recovery key ---
    final recovered = keys.unwrapWithRecoveryKey(
      wrapped: WrappedKey.fromBytes(
        base64.decode(loaded['wrappedByRecovery']! as String),
      ),
      recoveryKey: RecoveryKey.parse(sodium, shownToUser.toLowerCase()),
    );
    expect(cipher.decrypt(item: item, itemId: 'card-1', vaultKey: recovered), {
      'pin': '4321',
    });
  });
}
