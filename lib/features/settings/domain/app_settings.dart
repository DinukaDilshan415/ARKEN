import 'package:meta/meta.dart';

/// How long the vault may sit idle before it locks itself.
enum AutoLockDelay {
  oneMinute(Duration(minutes: 1), '1 minute'),
  fiveMinutes(Duration(minutes: 5), '5 minutes'),
  fifteenMinutes(Duration(minutes: 15), '15 minutes'),
  thirtyMinutes(Duration(minutes: 30), '30 minutes'),
  oneHour(Duration(hours: 1), '1 hour'),
  never(null, 'Never');

  const AutoLockDelay(this.duration, this.label);

  /// Null = never lock for inactivity.
  final Duration? duration;
  final String label;

  static AutoLockDelay parse(String? name) => AutoLockDelay.values.firstWhere(
    (d) => d.name == name,
    orElse: () => AppSettings.defaults.autoLockDelay,
  );
}

/// User preferences. Not secret; stored in the metadata database.
@immutable
class AppSettings {
  const AppSettings({
    this.autoLockDelay = AutoLockDelay.fiveMinutes,
    this.lockOnBackground = true,
    this.lastBackupAt,
    this.hiddenCategories = const {},
  });

  static const defaults = AppSettings();

  /// Clipboard values are cleared this long after copying (fixed).
  static const clipboardClearAfter = Duration(seconds: 30);

  final AutoLockDelay autoLockDelay;

  /// Lock as soon as the app is hidden (backgrounded or minimised).
  final bool lockOnBackground;

  /// When a backup was last exported from this device (null = never).
  final DateTime? lastBackupAt;

  /// Category ids not shown on the dashboard or in the sidebar. Their items
  /// stay in "All items" and search.
  final Set<String> hiddenCategories;

  AppSettings copyWith({
    AutoLockDelay? autoLockDelay,
    bool? lockOnBackground,
    DateTime? lastBackupAt,
    Set<String>? hiddenCategories,
  }) => AppSettings(
    autoLockDelay: autoLockDelay ?? this.autoLockDelay,
    lockOnBackground: lockOnBackground ?? this.lockOnBackground,
    lastBackupAt: lastBackupAt ?? this.lastBackupAt,
    hiddenCategories: hiddenCategories ?? this.hiddenCategories,
  );

  @override
  bool operator ==(Object other) =>
      other is AppSettings &&
      other.autoLockDelay == autoLockDelay &&
      other.lockOnBackground == lockOnBackground &&
      other.lastBackupAt == lastBackupAt &&
      other.hiddenCategories.length == hiddenCategories.length &&
      other.hiddenCategories.containsAll(hiddenCategories);

  @override
  int get hashCode => Object.hash(
    autoLockDelay,
    lockOnBackground,
    lastBackupAt,
    Object.hashAllUnordered(hiddenCategories),
  );
}
