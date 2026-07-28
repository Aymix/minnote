import 'package:flutter/material.dart';

/// The kinds of content blocks a note can hold. Each type can be individually
/// enabled/disabled from the Settings page (paragraph is always available).
enum BlockType {
  paragraph,
  heading1,
  heading2,
  heading3,
  bulleted,
  numbered,
  todo,
  code,
  quote,
  callout,
  table,
}

extension BlockTypeInfo on BlockType {
  String get id => name;

  String get label {
    switch (this) {
      case BlockType.paragraph:
        return 'Text';
      case BlockType.heading1:
        return 'Heading 1';
      case BlockType.heading2:
        return 'Heading 2';
      case BlockType.heading3:
        return 'Heading 3';
      case BlockType.bulleted:
        return 'Bulleted list';
      case BlockType.numbered:
        return 'Numbered list';
      case BlockType.todo:
        return 'To-do';
      case BlockType.code:
        return 'Code';
      case BlockType.quote:
        return 'Quote';
      case BlockType.callout:
        return 'Callout';
      case BlockType.table:
        return 'Table';
    }
  }

  IconData get icon {
    switch (this) {
      case BlockType.paragraph:
        return Icons.notes;
      case BlockType.heading1:
        return Icons.title;
      case BlockType.heading2:
        return Icons.text_fields;
      case BlockType.heading3:
        return Icons.short_text;
      case BlockType.bulleted:
        return Icons.format_list_bulleted;
      case BlockType.numbered:
        return Icons.format_list_numbered;
      case BlockType.todo:
        return Icons.check_box_outlined;
      case BlockType.code:
        return Icons.code;
      case BlockType.quote:
        return Icons.format_quote;
      case BlockType.callout:
        return Icons.lightbulb_outline;
      case BlockType.table:
        return Icons.grid_on;
    }
  }

  /// A text-only block carries its content in [Block.text]; a table carries it
  /// in [Block.rows] instead.
  bool get isTable => this == BlockType.table;
}

BlockType blockTypeFromId(String? id) {
  return BlockType.values.firstWhere(
    (t) => t.name == id,
    orElse: () => BlockType.paragraph,
  );
}

/// A single content block inside a note.
class Block {
  String id;
  BlockType type;
  String text;
  bool checked; // for todo blocks
  List<List<String>> rows; // for table blocks

  Block({
    required this.id,
    this.type = BlockType.paragraph,
    this.text = '',
    this.checked = false,
    List<List<String>>? rows,
  }) : rows = rows ?? _defaultTable();

  static List<List<String>> _defaultTable() => [
        ['', ''],
        ['', ''],
      ];

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'text': text,
        'checked': checked,
        'rows': rows,
      };

  factory Block.fromJson(Map<String, dynamic> j) => Block(
        id: j['id'] as String,
        type: blockTypeFromId(j['type'] as String?),
        text: (j['text'] as String?) ?? '',
        checked: (j['checked'] as bool?) ?? false,
        rows: (j['rows'] as List?)
            ?.map((r) => (r as List).map((c) => c.toString()).toList())
            .toList(),
      );
}

/// A note = title + ordered list of blocks, optionally inside a folder,
/// optionally carrying colored labels. Soft-deleted notes live in the trash.
class Note {
  String id;
  String? folderId;
  String title;
  List<Block> blocks;
  List<String> labelIds;
  bool deleted;
  DateTime createdAt;
  DateTime updatedAt;
  DateTime? deletedAt;

  Note({
    required this.id,
    this.folderId,
    this.title = '',
    List<Block>? blocks,
    List<String>? labelIds,
    this.deleted = false,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  })  : blocks = blocks ?? [Block(id: '${id}_b0')],
        labelIds = labelIds ?? [];

  String get displayTitle => title.trim().isEmpty ? 'Untitled' : title.trim();

  Map<String, dynamic> toJson() => {
        'id': id,
        'folderId': folderId,
        'title': title,
        'blocks': blocks.map((b) => b.toJson()).toList(),
        'labelIds': labelIds,
        'deleted': deleted,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
        'deletedAt': deletedAt?.toIso8601String(),
      };

  factory Note.fromJson(Map<String, dynamic> j) => Note(
        id: j['id'] as String,
        folderId: j['folderId'] as String?,
        title: (j['title'] as String?) ?? '',
        blocks: (j['blocks'] as List?)
            ?.map((b) => Block.fromJson(b as Map<String, dynamic>))
            .toList(),
        labelIds:
            (j['labelIds'] as List?)?.map((e) => e.toString()).toList() ?? [],
        deleted: (j['deleted'] as bool?) ?? false,
        createdAt: DateTime.parse(j['createdAt'] as String),
        updatedAt: DateTime.parse(j['updatedAt'] as String),
        deletedAt: j['deletedAt'] == null
            ? null
            : DateTime.parse(j['deletedAt'] as String),
      );
}

/// A folder groups notes. Flat, single-level (matches the chosen structure).
class Folder {
  String id;
  String name;
  DateTime createdAt;

  Folder({required this.id, required this.name, required this.createdAt});

  Map<String, dynamic> toJson() =>
      {'id': id, 'name': name, 'createdAt': createdAt.toIso8601String()};

  factory Folder.fromJson(Map<String, dynamic> j) => Folder(
        id: j['id'] as String,
        name: (j['name'] as String?) ?? 'Folder',
        createdAt: DateTime.parse(j['createdAt'] as String),
      );
}

/// A colored label that can be attached to notes.
class Label {
  String id;
  String name;
  int color; // ARGB value

  Label({required this.id, required this.name, required this.color});

  Color get colorValue => Color(color);

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'color': color};

  factory Label.fromJson(Map<String, dynamic> j) => Label(
        id: j['id'] as String,
        name: (j['name'] as String?) ?? 'Label',
        color: (j['color'] as num?)?.toInt() ?? 0xFF9E9E9E,
      );
}

/// The palette offered when creating labels.
const List<int> kLabelPalette = [
  0xFFE57373, // red
  0xFFFFB74D, // orange
  0xFFFFD54F, // yellow
  0xFF81C784, // green
  0xFF4DB6AC, // teal
  0xFF64B5F6, // blue
  0xFF9575CD, // purple
  0xFFF06292, // pink
  0xFF90A4AE, // gray
];
