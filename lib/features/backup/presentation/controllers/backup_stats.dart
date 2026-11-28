import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:arken/features/items/data/item_providers.dart';
import 'package:arken/features/items/presentation/controllers/items_controller.dart';

/// What a backup made now would contain: live items, attachment files and
/// an estimate of the plaintext size.
typedef BackupStats = ({int items, int files, int bytes});

final backupStatsProvider = FutureProvider<BackupStats>((ref) async {
  final items = await ref.watch(itemsControllerProvider.future);
  final attachments = await ref.watch(attachmentRepositoryProvider).listAll();
  final itemBytes = items.fold<int>(
    0,
    (sum, i) => sum + utf8.encode(jsonEncode(i.content.toJson())).length,
  );
  return (
    items: items.length,
    files: attachments.length,
    bytes: itemBytes + attachments.fold<int>(0, (s, a) => s + a.size),
  );
});

/// "Android", "iOS", "Windows", …
String platformLabel(String os) => switch (os) {
  'android' => 'Android',
  'ios' => 'iOS',
  'macos' => 'macOS',
  'windows' => 'Windows',
  'linux' => 'Linux',
  _ => os,
};
