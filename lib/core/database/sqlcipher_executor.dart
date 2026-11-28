import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:sqlite3/sqlite3.dart';

/// Applies a raw 256-bit SQLCipher key to a freshly opened connection and
/// verifies it. Throws if SQLCipher isn't linked or the key is wrong.
void applySqlCipherKey(Database db, String keyHex) {
  if (!RegExp(r'^[0-9a-f]{64}$').hasMatch(keyHex)) {
    throw ArgumentError('SQLCipher key must be 64 lowercase hex characters');
  }
  // Refuse to run on a plain SQLite build: data would be unencrypted.
  if (db.select('PRAGMA cipher_version').isEmpty) {
    throw StateError('SQLCipher is not available');
  }
  // Raw key syntax (x'..') skips SQLCipher's own PBKDF2: the key is already
  // uniformly random.
  db.execute("PRAGMA key = \"x'$keyHex'\";");
  // Fails here (not on a later query) if the key is wrong.
  db.select('SELECT count(*) FROM sqlite_master;');
  db.execute('PRAGMA foreign_keys = ON;');
}

/// An encrypted database file, opened on a background isolate.
QueryExecutor sqlCipherFileExecutor(File file, String keyHex) =>
    NativeDatabase.createInBackground(
      file,
      setup: (db) => applySqlCipherKey(db, keyHex),
    );

/// An encrypted in-memory database (tests).
QueryExecutor sqlCipherMemoryExecutor(String keyHex) =>
    NativeDatabase.memory(setup: (db) => applySqlCipherKey(db, keyHex));
