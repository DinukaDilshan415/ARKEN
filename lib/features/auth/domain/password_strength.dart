import 'dart:math' as math;

/// Rough master-password strength, shown as a 4-segment meter.
enum PasswordStrength {
  none(0, ''),
  weak(1, 'Weak'),
  fair(2, 'Fair'),
  strong(3, 'Strong'),
  veryStrong(4, 'Very strong');

  const PasswordStrength(this.segments, this.label);

  /// Number of filled meter segments (0–4).
  final int segments;
  final String label;
}

/// Checks shown under the create-password form.
class PasswordRequirements {
  const PasswordRequirements({
    required this.longEnough,
    required this.hasNumbersAndSymbols,
    required this.matches,
    required this.strength,
  });

  factory PasswordRequirements.check(String password, String confirmation) =>
      PasswordRequirements(
        longEnough: password.length >= minLength,
        hasNumbersAndSymbols:
            password.contains(RegExp(r'\d')) &&
            password.contains(RegExp(r'[^A-Za-z0-9]')),
        matches: password.isNotEmpty && password == confirmation,
        strength: estimatePasswordStrength(password),
      );

  static const minLength = 12;

  final bool longEnough;

  /// Recommended, not required: a long passphrase is fine without them.
  final bool hasNumbersAndSymbols;
  final bool matches;
  final PasswordStrength strength;

  /// Whether the user may continue with this password.
  bool get isAcceptable =>
      longEnough && matches && strength.index >= PasswordStrength.fair.index;
}

/// Very small list of passwords/fragments attackers try first.
const _common = [
  'password',
  'passw0rd',
  'qwerty',
  'azerty',
  'letmein',
  'welcome',
  'admin',
  'iloveyou',
  'monkey',
  'dragon',
  'master',
  'sunshine',
  'football',
  'baseball',
  'princess',
  'abc123',
  '123456',
  'arken',
];

/// Estimates strength from character-pool entropy, discounting repeats,
/// sequences (abc, 321) and common words. This is a UX hint only; the
/// real protection is Argon2id.
PasswordStrength estimatePasswordStrength(String password) {
  if (password.isEmpty) return PasswordStrength.none;

  var pool = 0;
  if (password.contains(RegExp('[a-z]'))) pool += 26;
  if (password.contains(RegExp('[A-Z]'))) pool += 26;
  if (password.contains(RegExp(r'\d'))) pool += 10;
  if (password.contains(RegExp(r'[ -/:-@\[-`{-~]'))) pool += 33;
  if (password.runes.any((r) => r > 0x7F)) pool += 64;

  final lower = password.toLowerCase();
  var effective = password.length.toDouble();

  // Common words count as a single "character".
  for (final word in _common) {
    var from = 0;
    while (true) {
      final i = lower.indexOf(word, from);
      if (i < 0) break;
      effective -= word.length - 1;
      from = i + word.length;
    }
  }

  // Repeats (aaa) and straight sequences (abc, 987) add little entropy.
  final units = lower.codeUnits;
  for (var i = 2; i < units.length; i++) {
    final d1 = units[i - 1] - units[i - 2];
    final d2 = units[i] - units[i - 1];
    if (d1 == d2 && d1.abs() <= 1) effective -= 0.75;
  }

  effective = math.max(effective, 1);
  final bits = effective * (math.log(math.max(pool, 1)) / math.ln2);

  if (bits < 45) return PasswordStrength.weak;
  if (bits < 60) return PasswordStrength.fair;
  if (bits < 80) return PasswordStrength.strong;
  return PasswordStrength.veryStrong;
}
