import 'package:meta/meta.dart';

/// Content the user edits. Everything here is encrypted at rest.
@immutable
class ItemContent {
  const ItemContent({
    required this.title,
    this.fields = const {},
    this.notes = '',
    this.favorite = false,
    this.tags = const [],
  });

  /// Throws [FormatException] if [json] isn't a valid payload.
  factory ItemContent.fromJson(Map<String, Object?> json) {
    if (json['v'] != payloadVersion) {
      throw const FormatException('Unsupported item payload version');
    }
    final fields = json['fields'];
    final tags = json['tags'];
    return ItemContent(
      title: json['title'] as String? ?? '',
      fields: fields is Map
          ? {for (final e in fields.entries) '${e.key}': '${e.value}'}
          : const {},
      notes: json['notes'] as String? ?? '',
      favorite: json['favorite'] as bool? ?? false,
      tags: tags is List ? [for (final t in tags) '$t'] : const [],
    );
  }

  static const payloadVersion = 1;

  final String title;

  /// Field values keyed by `TemplateField.key`.
  final Map<String, String> fields;
  final String notes;
  final bool favorite;
  final List<String> tags;

  Map<String, Object?> toJson() => {
    'v': payloadVersion,
    'title': title,
    'fields': fields,
    'notes': notes,
    'favorite': favorite,
    'tags': tags,
  };

  ItemContent copyWith({
    String? title,
    Map<String, String>? fields,
    String? notes,
    bool? favorite,
    List<String>? tags,
  }) => ItemContent(
    title: title ?? this.title,
    fields: fields ?? this.fields,
    notes: notes ?? this.notes,
    favorite: favorite ?? this.favorite,
    tags: tags ?? this.tags,
  );
}

/// A decrypted vault item plus its storage metadata.
@immutable
class VaultItem {
  const VaultItem({
    required this.id,
    required this.templateId,
    required this.content,
    required this.revision,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  final String id;
  final String templateId;
  final ItemContent content;

  /// Starts at 1 and increases on every change; used to reject stale writes.
  final int revision;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Set when moved to the trash.
  final DateTime? deletedAt;

  bool get isDeleted => deletedAt != null;
  String get title => content.title;

  VaultItem copyWith({ItemContent? content}) => VaultItem(
    id: id,
    templateId: templateId,
    content: content ?? this.content,
    revision: revision,
    createdAt: createdAt,
    updatedAt: updatedAt,
    deletedAt: deletedAt,
  );
}
