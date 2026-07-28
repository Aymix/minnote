import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import 'models.dart';

const _uuid = Uuid();

/// Central, local-only data store. Holds everything in memory and persists the
/// whole database to a single JSON file in the app-documents directory, with a
/// short debounce so typing auto-saves without hammering the disk.
class AppStore extends ChangeNotifier {
  AppStore._();

  static Future<AppStore> load() async {
    final store = AppStore._();
    await store._init();
    return store;
  }

  late File _file;
  Timer? _saveTimer;
  bool _loaded = false;
  bool get loaded => _loaded;

  List<Folder> folders = [];
  List<Note> notes = [];
  List<Label> labels = [];

  /// Block types the user has enabled in Settings. Paragraph is always on.
  Set<BlockType> enabledBlockTypes = {...BlockType.values};

  /// Whether the "Recent" section in the sidebar is collapsed (persisted).
  bool recentCollapsed = false;

  String? selectedNoteId;

  Future<void> _init() async {
    // Web has no local file storage — run in-memory (used only for layout
    // testing in a browser). Desktop persists to the app-documents directory.
    if (!kIsWeb) {
      final dir = await getApplicationDocumentsDirectory();
      final appDir = Directory('${dir.path}/MinNote');
      if (!await appDir.exists()) {
        await appDir.create(recursive: true);
      }
      _file = File('${appDir.path}/minnote.json');

      if (await _file.exists()) {
        try {
          final raw = jsonDecode(await _file.readAsString());
          _fromJson(raw as Map<String, dynamic>);
        } catch (e) {
          debugPrint('MinNote: failed to read data, starting fresh: $e');
        }
      }
    }

    if (notes.isEmpty && folders.isEmpty) {
      _seedWelcome();
    }
    _loaded = true;
    notifyListeners();
  }

  void _fromJson(Map<String, dynamic> j) {
    folders = (j['folders'] as List? ?? [])
        .map((e) => Folder.fromJson(e as Map<String, dynamic>))
        .toList();
    notes = (j['notes'] as List? ?? [])
        .map((e) => Note.fromJson(e as Map<String, dynamic>))
        .toList();
    labels = (j['labels'] as List? ?? [])
        .map((e) => Label.fromJson(e as Map<String, dynamic>))
        .toList();
    final enabled = (j['enabledBlockTypes'] as List?)
        ?.map((e) => blockTypeFromId(e.toString()))
        .toSet();
    if (enabled != null && enabled.isNotEmpty) {
      enabledBlockTypes = {BlockType.paragraph, ...enabled};
    }
    recentCollapsed = (j['recentCollapsed'] as bool?) ?? false;
  }

  Map<String, dynamic> _toJson() => {
        'version': 1,
        'folders': folders.map((f) => f.toJson()).toList(),
        'notes': notes.map((n) => n.toJson()).toList(),
        'labels': labels.map((l) => l.toJson()).toList(),
        'enabledBlockTypes': enabledBlockTypes.map((t) => t.name).toList(),
        'recentCollapsed': recentCollapsed,
      };

  void _seedWelcome() {
    final now = DateTime.now();
    final note = Note(
      id: _uuid.v4(),
      title: 'Welcome to MinNote',
      createdAt: now,
      updatedAt: now,
      blocks: [
        Block(id: _uuid.v4(), type: BlockType.heading2, text: 'A calm place to write'),
        Block(
            id: _uuid.v4(),
            type: BlockType.paragraph,
            text:
                'MinNote is a minimalistic, local-first notes app. Everything stays on this device.'),
        Block(
            id: _uuid.v4(),
            type: BlockType.callout,
            text: 'Tip: focus a block and use the floating toolbar to change its type.'),
        Block(id: _uuid.v4(), type: BlockType.todo, text: 'Create your first note', checked: false),
        Block(id: _uuid.v4(), type: BlockType.todo, text: 'Organize notes into folders', checked: false),
      ],
    );
    notes = [note];
    selectedNoteId = note.id;
  }

  // ---- persistence ----------------------------------------------------------

  void _scheduleSave() {
    notifyListeners();
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 400), _saveNow);
  }

  Future<void> _saveNow() async {
    if (kIsWeb) return; // no file persistence on web
    try {
      await _file.writeAsString(jsonEncode(_toJson()));
    } catch (e) {
      debugPrint('MinNote: save failed: $e');
    }
  }

  /// Force an immediate flush (e.g. before exporting).
  Future<void> flush() async {
    _saveTimer?.cancel();
    await _saveNow();
  }

  // ---- selection ------------------------------------------------------------

  Note? get selectedNote {
    if (selectedNoteId == null) return null;
    try {
      return notes.firstWhere((n) => n.id == selectedNoteId && !n.deleted);
    } catch (_) {
      return null;
    }
  }

  void selectNote(String? id) {
    selectedNoteId = id;
    notifyListeners();
  }

  // ---- folders --------------------------------------------------------------

  List<Folder> get sortedFolders =>
      [...folders]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

  Folder createFolder(String name) {
    final f = Folder(id: _uuid.v4(), name: name.trim().isEmpty ? 'New folder' : name.trim(), createdAt: DateTime.now());
    folders.add(f);
    _scheduleSave();
    return f;
  }

  void renameFolder(String id, String name) {
    final f = folders.firstWhere((f) => f.id == id);
    f.name = name.trim().isEmpty ? f.name : name.trim();
    _scheduleSave();
  }

  /// Deleting a folder moves its notes to the trash.
  void deleteFolder(String id) {
    for (final n in notes.where((n) => n.folderId == id && !n.deleted)) {
      n.deleted = true;
      n.deletedAt = DateTime.now();
    }
    folders.removeWhere((f) => f.id == id);
    _scheduleSave();
  }

  List<Note> notesInFolder(String? folderId) => activeNotes
      .where((n) => n.folderId == folderId)
      .toList()
    ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

  // ---- notes ----------------------------------------------------------------

  List<Note> get activeNotes => notes.where((n) => !n.deleted).toList();

  List<Note> get recentNotes => activeNotes
    ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

  List<Note> get trashedNotes => notes.where((n) => n.deleted).toList()
    ..sort((a, b) => (b.deletedAt ?? b.updatedAt).compareTo(a.deletedAt ?? a.updatedAt));

  Note createNote({String? folderId}) {
    final now = DateTime.now();
    final id = _uuid.v4();
    final note = Note(
      id: id,
      folderId: folderId,
      createdAt: now,
      updatedAt: now,
      blocks: [Block(id: _uuid.v4())],
    );
    notes.add(note);
    selectedNoteId = id;
    _scheduleSave();
    return note;
  }

  void touch(Note note) {
    note.updatedAt = DateTime.now();
    _scheduleSave();
  }

  void setTitle(Note note, String title) {
    note.title = title;
    touch(note);
  }

  void moveNoteToFolder(Note note, String? folderId) {
    note.folderId = folderId;
    touch(note);
  }

  void trashNote(Note note) {
    note.deleted = true;
    note.deletedAt = DateTime.now();
    if (selectedNoteId == note.id) selectedNoteId = null;
    _scheduleSave();
  }

  void restoreNote(Note note) {
    note.deleted = false;
    note.deletedAt = null;
    _scheduleSave();
  }

  void deleteNoteForever(Note note) {
    notes.removeWhere((n) => n.id == note.id);
    if (selectedNoteId == note.id) selectedNoteId = null;
    _scheduleSave();
  }

  void emptyTrash() {
    notes.removeWhere((n) => n.deleted);
    _scheduleSave();
  }

  // ---- blocks ---------------------------------------------------------------

  Block addBlockAfter(Note note, String afterBlockId, {BlockType type = BlockType.paragraph}) {
    final idx = note.blocks.indexWhere((b) => b.id == afterBlockId);
    final block = Block(id: _uuid.v4(), type: type);
    note.blocks.insert(idx < 0 ? note.blocks.length : idx + 1, block);
    touch(note);
    return block;
  }

  void changeBlockType(Note note, String blockId, BlockType type) {
    final b = note.blocks.firstWhere((b) => b.id == blockId);
    b.type = type;
    touch(note);
  }

  void removeBlock(Note note, String blockId) {
    if (note.blocks.length <= 1) {
      // keep at least one editable block
      final b = note.blocks.first;
      b.type = BlockType.paragraph;
      b.text = '';
      touch(note);
      return;
    }
    note.blocks.removeWhere((b) => b.id == blockId);
    touch(note);
  }

  void moveBlock(Note note, String blockId, int delta) {
    final idx = note.blocks.indexWhere((b) => b.id == blockId);
    final target = idx + delta;
    if (idx < 0 || target < 0 || target >= note.blocks.length) return;
    final b = note.blocks.removeAt(idx);
    note.blocks.insert(target, b);
    touch(note);
  }

  // ---- labels ---------------------------------------------------------------

  Label createLabel(String name, int color) {
    final l = Label(id: _uuid.v4(), name: name.trim().isEmpty ? 'Label' : name.trim(), color: color);
    labels.add(l);
    _scheduleSave();
    return l;
  }

  void deleteLabel(String id) {
    labels.removeWhere((l) => l.id == id);
    for (final n in notes) {
      n.labelIds.remove(id);
    }
    _scheduleSave();
  }

  Label? labelById(String id) {
    try {
      return labels.firstWhere((l) => l.id == id);
    } catch (_) {
      return null;
    }
  }

  void toggleNoteLabel(Note note, String labelId) {
    if (note.labelIds.contains(labelId)) {
      note.labelIds.remove(labelId);
    } else {
      note.labelIds.add(labelId);
    }
    touch(note);
  }

  // ---- settings -------------------------------------------------------------

  void setRecentCollapsed(bool collapsed) {
    recentCollapsed = collapsed;
    _scheduleSave();
  }

  void setBlockTypeEnabled(BlockType type, bool enabled) {
    if (type == BlockType.paragraph) return; // always on
    if (enabled) {
      enabledBlockTypes.add(type);
    } else {
      enabledBlockTypes.remove(type);
    }
    _scheduleSave();
  }

  bool isBlockTypeEnabled(BlockType type) =>
      type == BlockType.paragraph || enabledBlockTypes.contains(type);

  List<BlockType> get enabledTypesOrdered =>
      BlockType.values.where(isBlockTypeEnabled).toList();

  // ---- search ---------------------------------------------------------------

  /// Title-only search over active notes.
  List<Note> searchByTitle(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return [];
    return activeNotes
        .where((n) => n.displayTitle.toLowerCase().contains(q))
        .toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
  }
}
