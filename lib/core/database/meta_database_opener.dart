import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sodium/sodium.dart';

import 'meta_database.dart';
import 'sqlcipher_executor.dart';

/// The database file exists but its key is gone from secure storage, so it
/// can't be opened. Only a restore from backup can recover the data.
class DatabaseKeyMissingException implements Exception {
  const DatabaseKeyMissingException();

  @override
  String toString() => 'DatabaseKeyMissingException';
}

const _dbKeyName = 'arken.db_key.v1';

/// Holds only `vault_meta`; vault contents live in `vault_<id>.db`.
const _dbFileName = 'arken_meta.db';

/// Secure storage for the database key. Not biometric-gated: the database
/// must open before unlock to read `vault_meta`. Item contents are
/// additionally encrypted with the vault key.
const databaseKeyStorage = FlutterSecureStorage(
  aOptions: AndroidOptions(
    // Never silently wipe: losing this key loses the whole database.
    resetOnError: false,
    storageNamespace: 'arken_db',
  ),
  iOptions: IOSOptions(
    accessibility: KeychainAccessibility.unlocked_this_device,
  ),
  mOptions: MacOsOptions(
    accessibility: KeychainAccessibility.unlocked_this_device,
  ),
);

/// Opens (creating if needed) the metadata database in the app support
/// directory, keyed with a random 256-bit key held in secure storage.
///
/// This database must open *before* unlock (it holds the salt and wrapped
/// keys), so its key cannot come from the vault key.
Future<MetaDatabase> openMetaDatabase({
  required Sodium sodium,
  FlutterSecureStorage storage = databaseKeyStorage,
}) async {
  final dir = await getApplicationSupportDirectory();
  final file = File(p.join(dir.path, _dbFileName));

  var keyHex = await storage.read(key: _dbKeyName);
  if (keyHex == null) {
    if (file.existsSync()) throw const DatabaseKeyMissingException();
    keyHex = sodium.bin2hex(sodium.randombytes.buf(32));
    await storage.write(key: _dbKeyName, value: keyHex);
  }

  return MetaDatabase(sqlCipherFileExecutor(file, keyHex));
}
