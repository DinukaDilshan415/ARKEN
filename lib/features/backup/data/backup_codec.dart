import 'package:arken/features/backup/domain/backup_models.dart';
import 'package:arken/features/items/domain/attachment.dart';
import 'package:arken/features/items/domain/item_history.dart';
import 'package:arken/features/items/domain/item_template.dart';
import 'package:arken/features/items/domain/vault_item.dart';

/// JSON forms of the records in a backup (see `docs/backup.md`).
abstract final class BackupCodec {
  static Map<String, Object?> template(ItemTemplate t) => {
    'id': t.id,
    'name': t.name,
    'icon': t.icon,
    'isBuiltIn': t.isBuiltIn,
    'sortOrder': t.sortOrder,
    'fields': [for (final f in t.fields) f.toJson()],
  };

  static ItemTemplate templateFrom(Map<String, Object?> j) => _guard(
    () => ItemTemplate(
      id: j['id']! as String,
      name: j['name']! as String,
      icon: j['icon']! as String,
      isBuiltIn: j['isBuiltIn']! as bool,
      sortOrder: j['sortOrder']! as int,
      fields: [
        for (final f in j['fields']! as List)
          TemplateField.fromJson((f as Map).cast<String, Object?>()),
      ],
    ),
  );

  static Map<String, Object?> item(VaultItem i) => {
    'id': i.id,
    'templateId': i.templateId,
    'revision': i.revision,
    'createdAt': i.createdAt.toUtc().toIso8601String(),
    'updatedAt': i.updatedAt.toUtc().toIso8601String(),
    'deletedAt': i.deletedAt?.toUtc().toIso8601String(),
    'content': i.content.toJson(),
  };

  static VaultItem itemFrom(Map<String, Object?> j) => _guard(() {
    final deleted = j['deletedAt'] as String?;
    return VaultItem(
      id: j['id']! as String,
      templateId: j['templateId']! as String,
      revision: j['revision']! as int,
      createdAt: DateTime.parse(j['createdAt']! as String),
      updatedAt: DateTime.parse(j['updatedAt']! as String),
      deletedAt: deleted == null ? null : DateTime.parse(deleted),
      content: ItemContent.fromJson(
        (j['content']! as Map).cast<String, Object?>(),
      ),
    );
  });

  static Map<String, Object?> attachment(Attachment a) => {
    'id': a.id,
    'itemId': a.itemId,
    'name': a.name,
    'mimeType': a.mimeType,
    'size': a.size,
    'createdAt': a.createdAt.toUtc().toIso8601String(),
    'current': a.isCurrent,
  };

  static Attachment attachmentFrom(Map<String, Object?> j) => _guard(
    () => Attachment(
      id: j['id']! as String,
      itemId: j['itemId']! as String,
      name: j['name']! as String,
      mimeType: j['mimeType']! as String,
      size: j['size']! as int,
      createdAt: DateTime.parse(j['createdAt']! as String),
      // Format 1 had no history: every file was current.
      isCurrent: j['current'] as bool? ?? true,
    ),
  );

  static Map<String, Object?> history(ItemVersion v) => {
    'id': v.id,
    'itemId': v.itemId,
    'versionNumber': v.versionNumber,
    'createdAt': v.createdAt.toUtc().toIso8601String(),
    'changedFields': v.changedFields,
    'attachmentIds': v.attachmentIds.toList(),
    'content': v.content.toJson(),
  };

  static ItemVersion historyFrom(Map<String, Object?> j) => _guard(
    () => ItemVersion(
      id: j['id']! as String,
      itemId: j['itemId']! as String,
      versionNumber: j['versionNumber']! as int,
      createdAt: DateTime.parse(j['createdAt']! as String),
      changedFields: [for (final f in j['changedFields']! as List) f as String],
      attachmentIds: {for (final a in j['attachmentIds']! as List) a as String},
      content: ItemContent.fromJson(
        (j['content']! as Map).cast<String, Object?>(),
      ),
    ),
  );

  /// Malformed JSON inside an authentic backup is still "corrupt".
  static T _guard<T>(T Function() parse) {
    try {
      return parse();
    } on TypeError {
      throw const BackupCorruptException('Malformed record');
    } on FormatException {
      throw const BackupCorruptException('Malformed record');
    }
  }
}
