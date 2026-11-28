import 'dart:typed_data';

import 'package:sodium/sodium_sumo.dart';

/// Single libsodium instance shared by all crypto tests.
Future<SodiumSumo> initSodium() async => SodiumSumoInit.init();

/// Returns a copy of [bytes] with one bit flipped at [index].
Uint8List flipBit(Uint8List bytes, int index) {
  final copy = Uint8List.fromList(bytes);
  copy[index] ^= 0x01;
  return copy;
}

/// Copies a SecureKey's bytes for assertions (test-only).
Uint8List keyBytes(SecureKey key) => key.extractBytes();
