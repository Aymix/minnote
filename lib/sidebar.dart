import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'models.dart';
import 'store.dart';
import 'theme.dart';

class Sidebar extends StatefulWidget {
  const Sidebar({super.key, required this.onOpenSettings, required this.onOpenTrash});
  final VoidCallback onOpenSettings;
  final VoidCallback onOpenTrash;

  @override
  State<Sidebar> createState() => _SidebarState();
}

class _SidebarState extends State<Sidebar> {
  final _searchController = TextEditingController();
  final Set<String> _expanded = {}; // expanded folder ids
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    return Container(
      width: 268,
      decoration: const BoxDecoration(
        color: AppColors.sidebar,
        border: Border(right: BorderSide(color: AppColors.line)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _header(store),
          _search(),
          const SizedBox(height: 4),
          Expanded(
            child: _query.trim().isNotEmpty
                ? _searchResults(store)
                : ListView(
                    padding: const EdgeInsets.only(bottom: 12),
                    children: [
                      _recents(store),
                      const SizedBox(height: 8),
                      _folders(store),
                    ],
                  ),
          ),
          const Divider(height: 1),
          _footerButton(Icons.delete_outline, 'Trash', widget.onOpenTrash),
          _footerButton(Icons.settings_outlined, 'Settings', widget.onOpenSettings),
          const SizedBox(height: 6),
        ],
      ),
    );
  }

  Widget _header(AppStore store) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 10, 8),
      child: Row(
        children: [
          const Text('MinNote',
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.ink)),
          const Spacer(),
          IconButton(
            tooltip: 'New note',
            icon: const Icon(Icons.edit_outlined, size: 18),
            onPressed: () => store.createNote(),
          ),
        ],
      ),
    );
  }

  Widget _search() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: SizedBox(
        height: 34,
        child: TextField(
          controller: _searchController,
          style: const TextStyle(fontSize: 13, color: AppColors.ink),
          cursorColor: AppColors.accent,
          decoration: InputDecoration(
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(vertical: 8),
            prefixIcon: const Icon(Icons.search, size: 16, color: AppColors.inkFaint),
            prefixIconConstraints: const BoxConstraints(minWidth: 32),
            hintText: 'Search titles…',
            hintStyle: const TextStyle(fontSize: 13, color: AppColors.inkFaint),
            filled: true,
            fillColor: AppColors.surface,
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(7),
              borderSide: const BorderSide(color: AppColors.line),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(7),
              borderSide: const BorderSide(color: AppColors.accent),
            ),
          ),
          onChanged: (v) => setState(() => _query = v),
        ),
      ),
    );
  }

  Widget _searchResults(AppStore store) {
    final results = store.searchByTitle(_query);
    if (results.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Text('No notes found',
            style: TextStyle(color: AppColors.inkSoft, fontSize: 13)),
      );
    }
    return ListView(
      children: [
        _sectionLabel('${results.length} result${results.length == 1 ? '' : 's'}'),
        for (final n in results) _noteTile(store, n),
      ],
    );
  }

  Widget _recents(AppStore store) {
    final recent = store.recentNotes.take(6).toList();
    if (recent.isEmpty) return const SizedBox.shrink();
    final collapsed = store.recentCollapsed;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _collapsibleSectionLabel(
          'Recent',
          collapsed: collapsed,
          onTap: () => store.setRecentCollapsed(!collapsed),
        ),
        if (!collapsed) for (final n in recent) _noteTile(store, n),
      ],
    );
  }

  /// A section header that can be clicked to show/hide its contents.
  Widget _collapsibleSectionLabel(String text,
      {required bool collapsed, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 6, 8, 2),
        child: Row(
          children: [
            Icon(collapsed ? Icons.chevron_right : Icons.expand_more,
                size: 16, color: AppColors.inkFaint),
            const SizedBox(width: 2),
            Text(text.toUpperCase(),
                style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.6,
                    color: AppColors.inkFaint)),
          ],
        ),
      ),
    );
  }

  Widget _folders(AppStore store) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 8, 2),
          child: Row(
            children: [
              const Text('FOLDERS',
                  style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.6,
                      color: AppColors.inkFaint)),
              const Spacer(),
              InkWell(
                borderRadius: BorderRadius.circular(4),
                onTap: () => _createFolder(store),
                child: const Padding(
                  padding: EdgeInsets.all(3),
                  child: Icon(Icons.add, size: 16, color: AppColors.inkFaint),
                ),
              ),
            ],
          ),
        ),
        for (final f in store.sortedFolders) _folderTile(store, f),
        _looseNotes(store),
      ],
    );
  }

  Widget _folderTile(AppStore store, Folder folder) {
    final open = _expanded.contains(folder.id);
    final notes = store.notesInFolder(folder.id);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DragTarget<Note>(
          onWillAcceptWithDetails: (d) => d.data.folderId != folder.id,
          onAcceptWithDetails: (d) {
            store.moveNoteToFolder(d.data, folder.id);
            setState(() => _expanded.add(folder.id)); // reveal the moved note
          },
          builder: (context, candidate, rejected) => _RowTile(
            leading: Icon(open ? Icons.expand_more : Icons.chevron_right,
                size: 18, color: AppColors.inkSoft),
            icon: Icons.folder_outlined,
            label: folder.name,
            trailingCount: notes.length,
            dropActive: candidate.isNotEmpty,
            onTap: () => setState(() {
              open ? _expanded.remove(folder.id) : _expanded.add(folder.id);
            }),
            onSecondary: (pos) => _folderMenu(store, folder, pos),
          ),
        ),
        if (open)
          Padding(
            padding: const EdgeInsets.only(left: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final n in notes) _noteTile(store, n),
                _RowTile(
                  icon: Icons.add,
                  label: 'New note',
                  faint: true,
                  onTap: () => store.createNote(folderId: folder.id),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _looseNotes(AppStore store) {
    final notes = store.notesInFolder(null);
    // Hide entirely only when there's nothing to show and no folders to move
    // notes out of.
    if (notes.isEmpty && store.folders.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 4),
        DragTarget<Note>(
          onWillAcceptWithDetails: (d) => d.data.folderId != null,
          onAcceptWithDetails: (d) => store.moveNoteToFolder(d.data, null),
          builder: (context, candidate, rejected) => Container(
            decoration: BoxDecoration(
              color: candidate.isNotEmpty
                  ? AppColors.accentSoft
                  : Colors.transparent,
              border: candidate.isNotEmpty
                  ? Border.all(color: AppColors.accent, width: 1)
                  : null,
            ),
            child: _sectionLabel('No folder'),
          ),
        ),
        for (final n in notes) _noteTile(store, n),
      ],
    );
  }

  Widget _noteTile(AppStore store, Note note) {
    final selected = store.selectedNoteId == note.id;
    final labelColors = note.labelIds
        .map(store.labelById)
        .whereType<Label>()
        .map((l) => l.colorValue)
        .toList();
    final tile = _RowTile(
      icon: Icons.description_outlined,
      label: note.displayTitle,
      selected: selected,
      dots: labelColors,
      onTap: () => store.selectNote(note.id),
      onSecondary: (pos) => _noteMenu(store, note, pos),
    );
    // Drag a note onto a folder (or "No folder") to move it.
    return Draggable<Note>(
      data: note,
      dragAnchorStrategy: pointerDragAnchorStrategy,
      feedback: _dragChip(note.displayTitle),
      childWhenDragging: Opacity(opacity: 0.4, child: tile),
      child: tile,
    );
  }

  Widget _dragChip(String title) {
    return Material(
      color: Colors.transparent,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: AppColors.ink,
          borderRadius: BorderRadius.circular(6),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withValues(alpha: 0.25),
                blurRadius: 8,
                offset: const Offset(0, 2)),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.description_outlined, size: 14, color: Colors.white70),
            const SizedBox(width: 8),
            Text(title,
                style: const TextStyle(color: Colors.white, fontSize: 13)),
          ],
        ),
      ),
    );
  }

  Widget _sectionLabel(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 8, 2),
        child: Text(text.toUpperCase(),
            style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.6,
                color: AppColors.inkFaint)),
      );

  Widget _footerButton(IconData icon, String label, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
        child: Row(
          children: [
            Icon(icon, size: 17, color: AppColors.inkSoft),
            const SizedBox(width: 10),
            Text(label,
                style: const TextStyle(fontSize: 13, color: AppColors.inkSoft)),
          ],
        ),
      ),
    );
  }

  // ---- actions --------------------------------------------------------------

  Future<void> _createFolder(AppStore store) async {
    final name = await _promptText(context, 'New folder', 'Folder name');
    if (name != null) store.createFolder(name);
  }

  void _folderMenu(AppStore store, Folder folder, Offset pos) async {
    final choice = await showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(pos.dx, pos.dy, pos.dx, pos.dy),
      items: const [
        PopupMenuItem(value: 'new', child: Text('New note')),
        PopupMenuItem(value: 'rename', child: Text('Rename')),
        PopupMenuItem(value: 'delete', child: Text('Delete folder')),
      ],
    );
    if (!mounted) return;
    if (choice == 'new') {
      store.createNote(folderId: folder.id);
    } else if (choice == 'rename') {
      final name = await _promptText(context, 'Rename folder', 'Folder name',
          initial: folder.name);
      if (name != null) store.renameFolder(folder.id, name);
    } else if (choice == 'delete') {
      store.deleteFolder(folder.id);
    }
  }

  void _noteMenu(AppStore store, Note note, Offset pos) async {
    final others =
        store.sortedFolders.where((f) => f.id != note.folderId).toList();
    final items = <PopupMenuEntry<String>>[
      const PopupMenuItem(
        enabled: false,
        height: 30,
        child: Text('Move to folder',
            style: TextStyle(fontSize: 11, color: AppColors.inkFaint)),
      ),
      if (note.folderId != null)
        const PopupMenuItem(
          value: 'move:',
          child: Row(children: [
            Icon(Icons.folder_off_outlined, size: 16, color: AppColors.inkSoft),
            SizedBox(width: 8),
            Text('No folder'),
          ]),
        ),
      for (final f in others)
        PopupMenuItem(
          value: 'move:${f.id}',
          child: Row(children: [
            const Icon(Icons.folder_outlined, size: 16, color: AppColors.inkSoft),
            const SizedBox(width: 8),
            Flexible(child: Text(f.name, overflow: TextOverflow.ellipsis)),
          ]),
        ),
      const PopupMenuDivider(),
      const PopupMenuItem(value: 'trash', child: Text('Move to trash')),
    ];

    final choice = await showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(pos.dx, pos.dy, pos.dx, pos.dy),
      items: items,
    );
    if (choice == null) return;
    if (choice == 'trash') {
      store.trashNote(note);
    } else if (choice.startsWith('move:')) {
      final id = choice.substring(5);
      store.moveNoteToFolder(note, id.isEmpty ? null : id);
      if (id.isNotEmpty) setState(() => _expanded.add(id));
    }
  }
}

/// A single clickable row used throughout the sidebar.
class _RowTile extends StatefulWidget {
  const _RowTile({
    required this.icon,
    required this.label,
    this.leading,
    this.selected = false,
    this.faint = false,
    this.trailingCount,
    this.dots = const [],
    required this.onTap,
    this.onSecondary,
    this.dropActive = false,
  });

  final IconData icon;
  final String label;
  final Widget? leading;
  final bool selected;
  final bool faint;
  final int? trailingCount;
  final List<Color> dots;
  final VoidCallback onTap;
  final void Function(Offset globalPos)? onSecondary;
  final bool dropActive; // highlighted as a drag-and-drop target

  @override
  State<_RowTile> createState() => _RowTileState();
}

class _RowTileState extends State<_RowTile> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final bg = widget.dropActive
        ? AppColors.accentSoft
        : widget.selected
            ? AppColors.hover
            : (_hover
                ? AppColors.hover.withValues(alpha: 0.6)
                : Colors.transparent);
    final color = widget.faint ? AppColors.inkFaint : AppColors.ink;
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onSecondaryTapDown: widget.onSecondary == null
            ? null
            : (d) => widget.onSecondary!(d.globalPosition),
        child: InkWell(
          onTap: widget.onTap,
          child: Container(
            decoration: BoxDecoration(
              color: bg,
              border: widget.dropActive
                  ? Border.all(color: AppColors.accent, width: 1)
                  : null,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(
              children: [
                widget.leading ?? const SizedBox(width: 0),
                if (widget.leading != null) const SizedBox(width: 2),
                Icon(widget.icon, size: 16, color: AppColors.inkSoft),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    widget.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 13.5,
                        color: color,
                        fontWeight: widget.selected
                            ? FontWeight.w600
                            : FontWeight.w400),
                  ),
                ),
                for (final c in widget.dots.take(3))
                  Padding(
                    padding: const EdgeInsets.only(left: 3),
                    child: Container(
                        width: 7,
                        height: 7,
                        decoration:
                            BoxDecoration(color: c, shape: BoxShape.circle)),
                  ),
                if (widget.trailingCount != null && widget.trailingCount! > 0)
                  Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: Text('${widget.trailingCount}',
                        style: const TextStyle(
                            fontSize: 11, color: AppColors.inkFaint)),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Small reusable text-input dialog.
Future<String?> _promptText(BuildContext context, String title, String hint,
    {String initial = ''}) {
  final controller = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: AppColors.surface,
      title: Text(title, style: const TextStyle(fontSize: 17)),
      content: TextField(
        controller: controller,
        autofocus: true,
        cursorColor: AppColors.accent,
        decoration: InputDecoration(hintText: hint, border: const OutlineInputBorder()),
        onSubmitted: (v) => Navigator.pop(ctx, v),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.accent),
          onPressed: () => Navigator.pop(ctx, controller.text),
          child: const Text('OK'),
        ),
      ],
    ),
  );
}
