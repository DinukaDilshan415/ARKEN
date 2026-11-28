import 'package:meta/meta.dart';

import 'crypto_exceptions.dart';

/// Argon2id cost parameters for [KeyDerivation].
///
/// Stored (non-secret) next to the salt so the same key can be re-derived.
/// The algorithm is fixed to Argon2id v1.3 (`crypto_pwhash_ALG_ARGON2ID13`).
@immutable
class KdfParams {
  const KdfParams({required this.opsLimit, required this.memLimit});

  /// libsodium `crypto_pwhash_argon2id_*_INTERACTIVE`: 2 passes, 64 MiB.
  /// Also the minimum ARKEN accepts.
  static const interactive = KdfParams(opsLimit: 2, memLimit: 64 * _mib);

  /// libsodium `crypto_pwhash_argon2id_*_MODERATE`: 3 passes, 256 MiB.
  /// Default for new vaults.
  static const moderate = KdfParams(opsLimit: 3, memLimit: 256 * _mib);

  /// libsodium `crypto_pwhash_argon2id_*_SENSITIVE`: 4 passes, 1 GiB.
  /// Desktop only; too much memory for many phones.
  static const sensitive = KdfParams(opsLimit: 4, memLimit: 1024 * _mib);

  /// Default for newly created vaults.
  static const defaults = moderate;

  /// Identifier written to storage; only Argon2id v1.3 is supported.
  static const algorithm = 'argon2id13';

  static const _mib = 1024 * 1024;

  /// Number of Argon2 passes (time cost).
  final int opsLimit;

  /// Memory cost in bytes.
  final int memLimit;

  /// Throws [ArgumentError] if weaker than [interactive].
  ///
  /// This keeps a tampered header from silently downgrading the KDF.
  void validate() {
    if (opsLimit < interactive.opsLimit) {
      throw ArgumentError.value(opsLimit, 'opsLimit', 'below minimum');
    }
    if (memLimit < interactive.memLimit) {
      throw ArgumentError.value(memLimit, 'memLimit', 'below minimum');
    }
  }

  Map<String, Object> toJson() => {
    'alg': algorithm,
    'ops': opsLimit,
    'mem': memLimit,
  };

  /// Parses stored params; throws [CryptoFormatException] if invalid.
  factory KdfParams.fromJson(Map<String, Object?> json) {
    final alg = json['alg'];
    final ops = json['ops'];
    final mem = json['mem'];
    if (alg != algorithm) {
      throw const CryptoFormatException('Unsupported KDF algorithm');
    }
    if (ops is! int || mem is! int) {
      throw const CryptoFormatException('Invalid KDF parameters');
    }
    final params = KdfParams(opsLimit: ops, memLimit: mem);
    try {
      params.validate();
    } on ArgumentError {
      throw const CryptoFormatException('KDF parameters below minimum');
    }
    return params;
  }

  @override
  bool operator ==(Object other) =>
      other is KdfParams &&
      other.opsLimit == opsLimit &&
      other.memLimit == memLimit;

  @override
  int get hashCode => Object.hash(opsLimit, memLimit);

  @override
  String toString() => 'KdfParams(ops: $opsLimit, mem: $memLimit)';
}
