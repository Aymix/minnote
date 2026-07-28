import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'models.dart';
import 'pdf_export.dart';
import 'store.dart';
import 'theme.dart';

/// The right-hand editing pane: title, label chips, note actions, and the
/// block list. Owns the controllers/focus nodes for its blocks so that Enter
/// and Backspace can move focus between blocks.
class NoteEditor extends StatefulWidget {
  const NoteEditor({super.key, required this.note});
  final Note note;

  @override
  State<NoteEditor> createState() => _NoteEditorState();
}

class _NoteEditorState extends State<NoteEditor> {
  final _titleController = TextEditingController();
  final _titleFocus = FocusNode();
  final _scrollController = ScrollController();

  final Map<String, TextEditingController> _controllers = {};
  final Map<String, FocusNode> _nodes = {};
  final Map<String, LayerLink> _links = {};

  String? _activeBlockId;
  String? _pendingFocusId;
  int _pendingFocusOffset = -1; // -1 means "end of text"
  OverlayEntry? _toolbar;

  AppStore get store => context.read<AppStore>();

  @override
  void initState() {
    super.initState();
    _titleController.text = widget.note.title;
    _titleFocus.addListener(() {
      if (_titleFocus.hasFocus) _setActiveBlock(null);
    });
  }

  @override
  void didUpdateWidget(covariant NoteEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.note.id != widget.note.id) {
      _hideToolbar();
      _activeBlockId = null;
      _titleController.text = widget.note.title;
    }
  }

  @override
  void dispose() {
    _hideToolbar();
    _titleController.dispose();
    _titleFocus.dispose();
    _scrollController.dispose();
    for (final c in _controllers.values) {
      c.dispose();
    }
    for (final n in _nodes.values) {
      n.dispose();
    }
    super.dispose();
  }

  // ---- per-block controller / focus lifecycle -------------------------------

  TextEditingController _controllerFor(Block block) {
    final c = _controllers.putIfAbsent(
        block.id, () => TextEditingController(text: block.text));
    if (!(_nodes[block.id]?.hasFocus ?? false) && c.text != block.text) {
      c.value = c.value.copyWith(
        text: block.text,
        selection: TextSelection.collapsed(offset: block.text.length),
        composing: TextRange.empty,
      );
    }
    return c;
  }

  FocusNode _nodeFor(Block block) {
    return _nodes.putIfAbsent(block.id, () {
      final node = FocusNode();
      node.addListener(() {
        if (node.hasFocus) _setActiveBlock(block.id);
      });
      node.onKeyEvent = (n, event) => _onBlockKey(block.id, event);
      return node;
    });
  }

  LayerLink _linkFor(String id) => _links.putIfAbsent(id, () => LayerLink());

  void _pruneStale() {
    final ids = widget.note.blocks.map((b) => b.id).toSet();
    for (final key in _controllers.keys.toList()) {
      if (!ids.contains(key)) {
        _controllers.remove(key)?.dispose();
      }
    }
    for (final key in _nodes.keys.toList()) {
      if (!ids.contains(key)) {
        _nodes.remove(key)?.dispose();
      }
    }
    _links.removeWhere((k, v) => !ids.contains(k));
  }

  // ---- active block + floating toolbar --------------------------------------

  void _setActiveBlock(String? id) {
    if (_activeBlockId == id) return;
    _activeBlockId = id;
    if (id == null) {
      _hideToolbar();
    } else {
      _showToolbarFor(id);
    }
  }

  void _showToolbarFor(String blockId) {
    _hideToolbar();
    final overlay = Overlay.of(context);
    _toolbar = OverlayEntry(
      builder: (_) => _FloatingToolbar(
        link: _linkFor(blockId),
        currentType: _blockById(blockId)?.type ?? BlockType.paragraph,
        enabledTypes: store.enabledTypesOrdered,
        onSelectType: (t) => _convertActive(blockId, t),
        onMoveUp: () => _moveActive(blockId, -1),
        onMoveDown: () => _moveActive(blockId, 1),
        onDelete: () => _deleteActive(blockId),
      ),
    );
    overlay.insert(_toolbar!);
  }

  void _refreshToolbar() => _toolbar?.markNeedsBuild();

  void _hideToolbar() {
    _toolbar?.remove();
    _toolbar = null;
  }

  Block? _blockById(String id) {
    for (final b in widget.note.blocks) {
      if (b.id == id) return b;
    }
    return null;
  }

  void _convertActive(String blockId, BlockType type) {
    store.changeBlockType(widget.note, blockId, type);
    _refreshToolbar();
    setState(() {});
    _nodes[blockId]?.requestFocus();
  }

  void _moveActive(String blockId, int delta) {
    store.moveBlock(widget.note, blockId, delta);
    setState(() {});
    _scheduleFocus(blockId);
  }

  void _deleteActive(String blockId) {
    final idx = widget.note.blocks.indexWhere((b) => b.id == blockId);
    final prevId = idx > 0 ? widget.note.blocks[idx - 1].id : null;
    store.removeBlock(widget.note, blockId);
    _hideToolbar();
    setState(() {});
    if (prevId != null) _scheduleFocus(prevId);
  }

  // ---- keyboard behavior ----------------------------------------------------

  KeyEventResult _onBlockKey(String blockId, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final block = _blockById(blockId);
    if (block == null || block.type.isTable) return KeyEventResult.ignored;
    final controller = _controllers[blockId]!;
    final sel = controller.selection;

    if (event.logicalKey == LogicalKeyboardKey.enter &&
        !HardwareKeyboard.instance.isShiftPressed) {
      if (block.type == BlockType.code) return KeyEventResult.ignored;
      return _handleEnter(block, controller, sel);
    }

    if (event.logicalKey == LogicalKeyboardKey.backspace) {
      if (sel.isCollapsed && sel.baseOffset == 0) {
        return _handleBackspaceAtStart(block);
      }
    }
    return KeyEventResult.ignored;
  }

  KeyEventResult _handleEnter(
      Block block, TextEditingController controller, TextSelection sel) {
    // Empty list/todo item -> exit the list instead of adding another.
    final isList = block.type == BlockType.bulleted ||
        block.type == BlockType.numbered ||
        block.type == BlockType.todo;
    if (isList && controller.text.trim().isEmpty) {
      store.changeBlockType(widget.note, block.id, BlockType.paragraph);
      _refreshToolbar();
      setState(() {});
      return KeyEventResult.handled;
    }

    final offset = sel.isValid ? sel.baseOffset : controller.text.length;
    final before = controller.text.substring(0, offset);
    final after = controller.text.substring(offset);

    block.text = before;
    controller.text = before;

    final newType = isList ? block.type : BlockType.paragraph;
    final newBlock =
        store.addBlockAfter(widget.note, block.id, type: newType);
    newBlock.text = after;
    if (block.type == BlockType.todo) newBlock.checked = false;

    setState(() {});
    _scheduleFocus(newBlock.id, offset: 0);
    return KeyEventResult.handled;
  }

  KeyEventResult _handleBackspaceAtStart(Block block) {
    // First step out of a non-paragraph type.
    if (block.type != BlockType.paragraph) {
      store.changeBlockType(widget.note, block.id, BlockType.paragraph);
      _refreshToolbar();
      setState(() {});
      return KeyEventResult.handled;
    }
    // Otherwise merge into the previous block.
    final idx = widget.note.blocks.indexWhere((b) => b.id == block.id);
    if (idx <= 0) return KeyEventResult.ignored;
    final prev = widget.note.blocks[idx - 1];
    if (prev.type.isTable) return KeyEventResult.ignored;
    final joinAt = prev.text.length;
    prev.text = prev.text + block.text;
    _controllers[prev.id]?.text = prev.text;
    store.removeBlock(widget.note, block.id);
    setState(() {});
    _scheduleFocus(prev.id, offset: joinAt);
    return KeyEventResult.handled;
  }

  void _scheduleFocus(String blockId, {int offset = -1}) {
    _pendingFocusId = blockId;
    _pendingFocusOffset = offset;
    WidgetsBinding.instance.addPostFrameCallback((_) => _applyPendingFocus());
  }

  void _applyPendingFocus() {
    final id = _pendingFocusId;
    if (id == null) return;
    final node = _nodes[id];
    final controller = _controllers[id];
    if (node != null && controller != null) {
      node.requestFocus();
      final off =
          _pendingFocusOffset < 0 ? controller.text.length : _pendingFocusOffset;
      controller.selection = TextSelection.collapsed(
          offset: off.clamp(0, controller.text.length));
    }
    _pendingFocusId = null;
    _pendingFocusOffset = -1;
  }

  // ---- block editing --------------------------------------------------------

  void _onBlockChanged(Block block, String value) {
    block.text = value;
    store.touch(widget.note);
  }

  void _addBlockBelow(String afterId) {
    final b = store.addBlockAfter(widget.note, afterId);
    setState(() {});
    _scheduleFocus(b.id, offset: 0);
  }

  // ---- build ----------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    context.watch<AppStore>();
    _pruneStale();
    final note = widget.note;

    return Container(
      color: AppColors.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _EditorTopBar(note: note),
          Expanded(
            child: Scrollbar(
              controller: _scrollController,
              child: SingleChildScrollView(
                controller: _scrollController,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 720),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(40, 28, 40, 200),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _titleField(note),
                          _LabelStrip(note: note),
                          const SizedBox(height: 8),
                          for (final block in note.blocks)
                            _BlockRow(
                              key: ValueKey(block.id),
                              note: note,
                              block: block,
                              controller: _controllerFor(block),
                              focusNode: _nodeFor(block),
                              link: _linkFor(block.id),
                              onChanged: (v) => _onBlockChanged(block, v),
                              onAddBelow: () => _addBlockBelow(block.id),
                              onTableChanged: () => setState(() {}),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _titleField(Note note) {
    return TextField(
      controller: _titleController,
      focusNode: _titleFocus,
      maxLines: null,
      style: const TextStyle(
        fontSize: 32,
        fontWeight: FontWeight.w700,
        color: AppColors.ink,
        height: 1.2,
      ),
      cursorColor: AppColors.accent,
      decoration: const InputDecoration(
        border: InputBorder.none,
        isCollapsed: true,
        hintText: 'Untitled',
        hintStyle: TextStyle(
          fontSize: 32,
          fontWeight: FontWeight.w700,
          color: AppColors.inkFaint,
        ),
      ),
      textInputAction: TextInputAction.next,
      onChanged: (v) => store.setTitle(note, v),
      onSubmitted: (_) {
        if (note.blocks.isNotEmpty) {
          _scheduleFocus(note.blocks.first.id, offset: 0);
        }
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Top bar: labels, move-to-folder, export, delete
// ---------------------------------------------------------------------------

class _EditorTopBar extends StatelessWidget {
  const _EditorTopBar({required this.note});
  final Note note;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final folderName = note.folderId == null
        ? 'No folder'
        : (store.folders
                .where((f) => f.id == note.folderId)
                .map((f) => f.name)
                .firstOrNull ??
            'No folder');

    return Container(
      height: 46,
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.line)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: [
          PopupMenuButton<String?>(
            tooltip: 'Move to folder',
            position: PopupMenuPosition.under,
            onSelected: (v) => store.moveNoteToFolder(note, v),
            itemBuilder: (_) => [
              const PopupMenuItem<String?>(value: null, child: Text('No folder')),
              ...store.sortedFolders.map(
                (f) => PopupMenuItem<String?>(value: f.id, child: Text(f.name)),
              ),
            ],
            child: _barChip(Icons.folder_open, folderName),
          ),
          const Spacer(),
          _LabelButton(note: note),
          const SizedBox(width: 4),
          IconButton(
            tooltip: 'Export to PDF',
            icon: const Icon(Icons.picture_as_pdf_outlined),
            onPressed: () async {
              await store.flush();
              await exportNoteToPdf(note);
            },
          ),
          IconButton(
            tooltip: 'Move to trash',
            icon: const Icon(Icons.delete_outline),
            onPressed: () => store.trashNote(note),
          ),
        ],
      ),
    );
  }

  Widget _barChip(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(6)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: AppColors.inkSoft),
          const SizedBox(width: 6),
          Text(text,
              style: const TextStyle(fontSize: 13, color: AppColors.inkSoft)),
          const Icon(Icons.arrow_drop_down, size: 18, color: AppColors.inkFaint),
        ],
      ),
    );
  }
}

extension _FirstOrNull<E> on Iterable<E> {
  E? get firstOrNull => isEmpty ? null : first;
}

// ---------------------------------------------------------------------------
// Labels
// ---------------------------------------------------------------------------

class _LabelStrip extends StatelessWidget {
  const _LabelStrip({required this.note});
  final Note note;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final labels = note.labelIds
        .map(store.labelById)
        .whereType<Label>()
        .toList();
    if (labels.isEmpty) return const SizedBox(height: 4);
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final l in labels)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: l.colorValue.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: l.colorValue.withValues(alpha: 0.5)),
              ),
              child: Text(l.name,
                  style: TextStyle(
                      fontSize: 12,
                      color: HSLColor.fromColor(l.colorValue)
                          .withLightness(0.30)
                          .toColor())),
            ),
        ],
      ),
    );
  }
}

class _LabelButton extends StatelessWidget {
  const _LabelButton({required this.note});
  final Note note;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Labels',
      icon: const Icon(Icons.label_outline),
      onPressed: () => _showLabelPicker(context, note),
    );
  }
}

void _showLabelPicker(BuildContext context, Note note) {
  final store = context.read<AppStore>();
  showDialog(
    context: context,
    builder: (ctx) {
      return StatefulBuilder(builder: (ctx, setLocal) {
        final nameController = TextEditingController();
        int selectedColor = kLabelPalette.first;
        return AlertDialog(
          backgroundColor: AppColors.surface,
          title: const Text('Labels', style: TextStyle(fontSize: 18)),
          content: SizedBox(
            width: 340,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (store.labels.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 8),
                    child: Text('No labels yet. Create one below.',
                        style: TextStyle(color: AppColors.inkSoft, fontSize: 13)),
                  ),
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        for (final l in store.labels)
                          CheckboxListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            controlAffinity: ListTileControlAffinity.leading,
                            activeColor: AppColors.accent,
                            value: note.labelIds.contains(l.id),
                            onChanged: (_) => setLocal(
                                () => store.toggleNoteLabel(note, l.id)),
                            title: Row(
                              children: [
                                Container(
                                  width: 12,
                                  height: 12,
                                  decoration: BoxDecoration(
                                      color: l.colorValue,
                                      shape: BoxShape.circle),
                                ),
                                const SizedBox(width: 8),
                                Text(l.name),
                                const Spacer(),
                                IconButton(
                                  icon: const Icon(Icons.close, size: 15),
                                  onPressed: () =>
                                      setLocal(() => store.deleteLabel(l.id)),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const Divider(),
                const SizedBox(height: 4),
                const Text('New label',
                    style: TextStyle(fontSize: 12, color: AppColors.inkSoft)),
                const SizedBox(height: 6),
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(
                    isDense: true,
                    hintText: 'Label name',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                StatefulBuilder(builder: (ctx, setColor) {
                  return Wrap(
                    spacing: 6,
                    children: [
                      for (final c in kLabelPalette)
                        GestureDetector(
                          onTap: () => setColor(() => selectedColor = c),
                          child: Container(
                            width: 22,
                            height: 22,
                            decoration: BoxDecoration(
                              color: Color(c),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: selectedColor == c
                                    ? AppColors.ink
                                    : Colors.transparent,
                                width: 2,
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                }),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Done'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.accent),
              onPressed: () {
                if (nameController.text.trim().isEmpty) return;
                final l = store.createLabel(nameController.text, selectedColor);
                setLocal(() => store.toggleNoteLabel(note, l.id));
                nameController.clear();
              },
              child: const Text('Add'),
            ),
          ],
        );
      });
    },
  );
}

// ---------------------------------------------------------------------------
// Floating toolbar (overlay anchored above the focused block)
// ---------------------------------------------------------------------------

class _FloatingToolbar extends StatelessWidget {
  const _FloatingToolbar({
    required this.link,
    required this.currentType,
    required this.enabledTypes,
    required this.onSelectType,
    required this.onMoveUp,
    required this.onMoveDown,
    required this.onDelete,
  });

  final LayerLink link;
  final BlockType currentType;
  final List<BlockType> enabledTypes;
  final ValueChanged<BlockType> onSelectType;
  final VoidCallback onMoveUp;
  final VoidCallback onMoveDown;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: 0,
      top: 0,
      child: CompositedTransformFollower(
        link: link,
        showWhenUnlinked: false,
        targetAnchor: Alignment.topLeft,
        followerAnchor: Alignment.bottomLeft,
        offset: const Offset(0, -8),
        // Buttons must not steal focus from the block's TextField, or the
        // selection would be lost the moment the toolbar is clicked.
        child: Focus(
          canRequestFocus: false,
          descendantsAreFocusable: false,
          child: Material(
            elevation: 4,
            borderRadius: BorderRadius.circular(8),
            color: AppColors.ink,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final t in enabledTypes)
                    _ToolbarButton(
                      icon: t.icon,
                      tooltip: t.label,
                      active: t == currentType,
                      onTap: () => onSelectType(t),
                    ),
                  _divider(),
                  _ToolbarButton(
                      icon: Icons.arrow_upward, tooltip: 'Move up', onTap: onMoveUp),
                  _ToolbarButton(
                      icon: Icons.arrow_downward,
                      tooltip: 'Move down',
                      onTap: onMoveDown),
                  _ToolbarButton(
                      icon: Icons.delete_outline,
                      tooltip: 'Delete block',
                      onTap: onDelete),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _divider() => Container(
        width: 1,
        height: 20,
        margin: const EdgeInsets.symmetric(horizontal: 3),
        color: Colors.white24,
      );
}

class _ToolbarButton extends StatelessWidget {
  const _ToolbarButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.active = false,
  });
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(6),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: active ? Colors.white24 : Colors.transparent,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Icon(icon,
              size: 17,
              color: active ? Colors.white : Colors.white70),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// A single block row: gutter controls + the block content
// ---------------------------------------------------------------------------

class _BlockRow extends StatefulWidget {
  const _BlockRow({
    super.key,
    required this.note,
    required this.block,
    required this.controller,
    required this.focusNode,
    required this.link,
    required this.onChanged,
    required this.onAddBelow,
    required this.onTableChanged,
  });

  final Note note;
  final Block block;
  final TextEditingController controller;
  final FocusNode focusNode;
  final LayerLink link;
  final ValueChanged<String> onChanged;
  final VoidCallback onAddBelow;
  final VoidCallback onTableChanged;

  @override
  State<_BlockRow> createState() => _BlockRowState();
}

class _BlockRowState extends State<_BlockRow> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 1),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 28,
              child: AnimatedOpacity(
                opacity: _hover ? 1 : 0,
                duration: const Duration(milliseconds: 120),
                child: Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(4),
                    onTap: widget.onAddBelow,
                    child: const Icon(Icons.add,
                        size: 18, color: AppColors.inkFaint),
                  ),
                ),
              ),
            ),
            Expanded(
              child: CompositedTransformTarget(
                link: widget.link,
                child: widget.block.type.isTable
                    ? _TableBlock(
                        block: widget.block,
                        onChanged: widget.onTableChanged,
                        note: widget.note,
                      )
                    : _TextBlock(
                        block: widget.block,
                        controller: widget.controller,
                        focusNode: widget.focusNode,
                        onChanged: widget.onChanged,
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Text block (all non-table types)
// ---------------------------------------------------------------------------

class _TextBlock extends StatelessWidget {
  const _TextBlock({
    required this.block,
    required this.controller,
    required this.focusNode,
    required this.onChanged,
  });
  final Block block;
  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final store = context.read<AppStore>();
    final style = _styleFor(block.type);
    final hint = _hintFor(block.type);

    final field = TextField(
      controller: controller,
      focusNode: focusNode,
      maxLines: null,
      style: style,
      cursorColor: AppColors.accent,
      keyboardType: TextInputType.multiline,
      textInputAction: TextInputAction.newline,
      decoration: InputDecoration(
        border: InputBorder.none,
        isCollapsed: true,
        hintText: hint,
        hintStyle: style.copyWith(color: AppColors.inkFaint),
      ),
      onChanged: onChanged,
    );

    switch (block.type) {
      case BlockType.todo:
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2, right: 8),
              child: SizedBox(
                width: 18,
                height: 18,
                child: Checkbox(
                  value: block.checked,
                  activeColor: AppColors.accent,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  visualDensity: VisualDensity.compact,
                  onChanged: (v) {
                    block.checked = v ?? false;
                    store.touch(_findNote(store, block));
                  },
                ),
              ),
            ),
            Expanded(
              child: DefaultTextStyle(
                style: style,
                child: Opacity(
                  opacity: block.checked ? 0.5 : 1,
                  child: field,
                ),
              ),
            ),
          ],
        );
      case BlockType.bulleted:
        return _withMarker('•', field, style);
      case BlockType.numbered:
        return _withMarker('${_numberOf(store, block)}.', field, style);
      case BlockType.quote:
        return Container(
          padding: const EdgeInsets.only(left: 14),
          decoration: const BoxDecoration(
            border:
                Border(left: BorderSide(color: AppColors.inkFaint, width: 3)),
          ),
          child: field,
        );
      case BlockType.code:
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.codeBg,
            borderRadius: BorderRadius.circular(6),
          ),
          child: field,
        );
      case BlockType.callout:
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.calloutBg,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(right: 8, top: 1),
                child: Icon(Icons.lightbulb_outline,
                    size: 18, color: Color(0xFFB08843)),
              ),
              Expanded(child: field),
            ],
          ),
        );
      default:
        return field;
    }
  }

  Widget _withMarker(String marker, Widget field, TextStyle style) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(right: 8, top: 0),
          child: Text(marker, style: style),
        ),
        Expanded(child: field),
      ],
    );
  }

  static Note _findNote(AppStore store, Block block) {
    return store.notes.firstWhere(
        (n) => n.blocks.any((b) => b.id == block.id),
        orElse: () => store.notes.first);
  }

  int _numberOf(AppStore store, Block block) {
    final note = _findNote(store, block);
    var count = 0;
    for (final b in note.blocks) {
      if (b.type == BlockType.numbered) {
        count++;
        if (b.id == block.id) return count;
      } else {
        count = 0;
      }
    }
    return 1;
  }

  String _hintFor(BlockType type) {
    switch (type) {
      case BlockType.heading1:
      case BlockType.heading2:
      case BlockType.heading3:
        return 'Heading';
      case BlockType.code:
        return 'Code';
      case BlockType.quote:
        return 'Quote';
      case BlockType.callout:
        return 'Callout';
      case BlockType.todo:
        return 'To-do';
      case BlockType.bulleted:
      case BlockType.numbered:
        return 'List item';
      default:
        return "Type here…";
    }
  }

  TextStyle _styleFor(BlockType type) {
    const ink = AppColors.ink;
    switch (type) {
      case BlockType.heading1:
        return const TextStyle(
            fontSize: 26, fontWeight: FontWeight.w700, color: ink, height: 1.3);
      case BlockType.heading2:
        return const TextStyle(
            fontSize: 21, fontWeight: FontWeight.w700, color: ink, height: 1.3);
      case BlockType.heading3:
        return const TextStyle(
            fontSize: 17, fontWeight: FontWeight.w700, color: ink, height: 1.3);
      case BlockType.code:
        return const TextStyle(
            fontFamily: 'monospace', fontSize: 13.5, color: ink, height: 1.5);
      case BlockType.quote:
        return const TextStyle(
            fontSize: 16,
            fontStyle: FontStyle.italic,
            color: AppColors.inkSoft,
            height: 1.5);
      default:
        return const TextStyle(fontSize: 16, color: ink, height: 1.6);
    }
  }
}

// ---------------------------------------------------------------------------
// Simple table block
// ---------------------------------------------------------------------------

class _TableBlock extends StatefulWidget {
  const _TableBlock(
      {required this.block, required this.onChanged, required this.note});
  final Block block;
  final Note note;
  final VoidCallback onChanged;

  @override
  State<_TableBlock> createState() => _TableBlockState();
}

class _TableBlockState extends State<_TableBlock> {
  AppStore get store => context.read<AppStore>();

  void _commit() {
    store.touch(widget.note);
    widget.onChanged();
  }

  void _addRow() {
    final cols = widget.block.rows.isEmpty ? 2 : widget.block.rows.first.length;
    widget.block.rows.add(List.filled(cols, '', growable: true));
    setState(_commit);
  }

  void _addColumn() {
    for (final row in widget.block.rows) {
      row.add('');
    }
    setState(_commit);
  }

  @override
  Widget build(BuildContext context) {
    final rows = widget.block.rows;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            decoration: BoxDecoration(
              border: Border.all(color: AppColors.line),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Column(
              children: [
                for (var r = 0; r < rows.length; r++)
                  Row(
                    children: [
                      for (var c = 0; c < rows[r].length; c++)
                        Expanded(
                          child: Container(
                            decoration: BoxDecoration(
                              border: Border(
                                right: c < rows[r].length - 1
                                    ? const BorderSide(color: AppColors.line)
                                    : BorderSide.none,
                                bottom: r < rows.length - 1
                                    ? const BorderSide(color: AppColors.line)
                                    : BorderSide.none,
                              ),
                            ),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 6),
                            child: TextFormField(
                              initialValue: rows[r][c],
                              maxLines: null,
                              style: TextStyle(
                                fontSize: 14,
                                color: AppColors.ink,
                                fontWeight:
                                    r == 0 ? FontWeight.w600 : FontWeight.w400,
                              ),
                              cursorColor: AppColors.accent,
                              decoration: const InputDecoration(
                                isCollapsed: true,
                                border: InputBorder.none,
                                hintText: '',
                              ),
                              onChanged: (v) {
                                rows[r][c] = v;
                                store.touch(widget.note);
                              },
                            ),
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              _tinyButton(Icons.add, 'Row', _addRow),
              const SizedBox(width: 8),
              _tinyButton(Icons.add, 'Column', _addColumn),
            ],
          ),
        ],
      ),
    );
  }

  Widget _tinyButton(IconData icon, String label, VoidCallback onTap) {
    return InkWell(
      borderRadius: BorderRadius.circular(4),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: AppColors.inkSoft),
            const SizedBox(width: 3),
            Text(label,
                style: const TextStyle(fontSize: 12, color: AppColors.inkSoft)),
          ],
        ),
      ),
    );
  }
}
