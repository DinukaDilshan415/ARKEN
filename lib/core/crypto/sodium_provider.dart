import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sodium/sodium_sumo.dart';

import 'attachment_cipher.dart';
import 'item_cipher.dart';
import 'key_derivation.dart';
import 'password_generator.dart';
import 'vault_key_manager.dart';

/// The initialized libsodium instance.
///
/// Must be overridden at startup with the result of `SodiumSumoInit.init()`
/// (see `main.dart`) or in tests.
final sodiumProvider = Provider<SodiumSumo>(
  (ref) => throw UnimplementedError('sodiumProvider must be overridden'),
);

final keyDerivationProvider = Provider<KeyDerivation>(
  (ref) => KeyDerivation(ref.watch(sodiumProvider)),
);

final vaultKeyManagerProvider = Provider<VaultKeyManager>(
  (ref) => VaultKeyManager(ref.watch(sodiumProvider)),
);

final itemCipherProvider = Provider<ItemCipher>(
  (ref) => ItemCipher(ref.watch(sodiumProvider)),
);

final passwordGeneratorProvider = Provider<PasswordGenerator>(
  (ref) => PasswordGenerator(ref.watch(sodiumProvider)),
);

final attachmentCipherProvider = Provider<AttachmentCipher>(
  (ref) => AttachmentCipher(ref.watch(sodiumProvider)),
);

/// Encrypts attachment metadata (name, type, size) with its own
/// associated-data context.
final attachmentMetaCipherProvider = Provider<ItemCipher>(
  (ref) => ItemCipher(
    ref.watch(sodiumProvider),
    context: ItemCipher.attachmentMetaContext,
  ),
);
