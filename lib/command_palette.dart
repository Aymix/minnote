import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'store.dart';
import 'theme.dart';

/// A lightweight Cmd/Ctrl+K launcher: jump to a note by title or run a quick
/// action (new note, settings, trash). Mouse and keyboard both work.
void showCommandPalette(
  BuildContext context, {
  required VoidCallback onOpenSettings,
  required VoidCallback onOpenTrash,
  required VoidCallback onSelectNote,
}) {
  final store = context.read<AppStore>();
  showDialog(
    context: context,
    barrierColor: Colors.black26,
    builder: (ctx) => _CommandPalette(
      store: store,
      onOpenSettings: onOpenSettings,
      onOpenTrash: onOpenTrash,
      onSelectNote: onSelectNote,
    ),
  );
}

class _CommandPalette extends StatefulWidget {
  const _CommandPalette({
    required this.store,
    required this.onOpenSettings,
    required this.onOpenTrash,
    required this.onSelectNote,
  });
  final AppStore store;
  final VoidCallback onOpenSettings;
  final VoidCallback onOpenTrash;
  final VoidCallback onSelectNote;

  @override
  State<_CommandPalette> createState() => _CommandPaletteState();
}

class _CommandPaletteState extends State<_CommandPalette> {
  final _controller = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  List<_PaletteItem> get _items {
    final store = widget.store;
    final q = _query.trim().toLowerCase();
    final items = <_PaletteItem>[];

    // Actions
    final actions = <_PaletteItem>[
      _PaletteItem(
        icon: Icons.add,
        label: 'New note',
        onRun: () {
          store.createNote();
          widget.onSelectNote();
        },
      ),
      _PaletteItem(
          icon: Icons.settings_outlined,
          label: 'Open settings',
          onRun: widget.onOpenSettings),
      _PaletteItem(
          icon: Icons.delete_outline,
          label: 'Open trash',
          onRun: widget.onOpenTrash),
    ];
    items.addAll(
        actions.where((a) => q.isEmpty || a.label.toLowerCase().contains(q)));

    // Notes by title
    final notes = q.isEmpty ? store.recentNotes.take(8).toList() : store.searchByTitle(q);
    for (final n in notes) {
      items.add(_PaletteItem(
        icon: Icons.description_outlined,
        label: n.displayTitle,
        onRun: () {
          store.selectNote(n.id);
          widget.onSelectNote();
        },
      ));
    }
    return items;
  }

  void _run(_PaletteItem item) {
    Navigator.pop(context);
    item.onRun();
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    return Dialog(
      alignment: Alignment.topCenter,
      insetPadding: const EdgeInsets.only(top: 120, left: 24, right: 24),
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560, maxHeight: 420),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
              child: TextField(
                controller: _controller,
                autofocus: true,
                cursorColor: AppColors.accent,
                style: const TextStyle(fontSize: 16, color: AppColors.ink),
                decoration: const InputDecoration(
                  border: InputBorder.none,
                  isCollapsed: true,
                  icon: Icon(Icons.search, size: 20, color: AppColors.inkFaint),
                  hintText: 'Search notes or run a command…',
                  hintStyle: TextStyle(color: AppColors.inkFaint, fontSize: 16),
                ),
                onChanged: (v) => setState(() => _query = v),
                onSubmitted: (_) {
                  if (items.isNotEmpty) _run(items.first);
                },
              ),
            ),
            const Divider(height: 1),
            Flexible(
              child: items.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(24),
                      child: Text('No matches',
                          style: TextStyle(color: AppColors.inkSoft)),
                    )
                  : ListView.builder(
                      shrinkWrap: true,
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      itemCount: items.length,
                      itemBuilder: (_, i) {
                        final item = items[i];
                        return InkWell(
                          onTap: () => _run(item),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 10),
                            child: Row(
                              children: [
                                Icon(item.icon,
                                    size: 17, color: AppColors.inkSoft),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(item.label,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                          fontSize: 14, color: AppColors.ink)),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PaletteItem {
  _PaletteItem({required this.icon, required this.label, required this.onRun});
  final IconData icon;
  final String label;
  final VoidCallback onRun;
}
