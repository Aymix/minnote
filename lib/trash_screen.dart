import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import 'store.dart';
import 'theme.dart';

/// The recycle bin: restore soft-deleted notes or delete them permanently.
class TrashScreen extends StatelessWidget {
  const TrashScreen({super.key, required this.onClose});
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final trashed = store.trashedNotes;
    final fmt = DateFormat('MMM d, y · h:mm a');

    return Container(
      color: AppColors.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 46,
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: AppColors.line)),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                IconButton(
                  tooltip: 'Back',
                  icon: const Icon(Icons.arrow_back, size: 18),
                  onPressed: onClose,
                ),
                const SizedBox(width: 4),
                const Text('Trash',
                    style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppColors.ink)),
                const Spacer(),
                if (trashed.isNotEmpty)
                  TextButton.icon(
                    icon: const Icon(Icons.delete_forever, size: 16),
                    label: const Text('Empty trash'),
                    style: TextButton.styleFrom(foregroundColor: AppColors.inkSoft),
                    onPressed: () async {
                      final ok = await _confirm(context,
                          'Empty trash?', 'This permanently deletes all notes in the trash.');
                      if (ok) store.emptyTrash();
                    },
                  ),
              ],
            ),
          ),
          Expanded(
            child: trashed.isEmpty
                ? const Center(
                    child: Text('Trash is empty',
                        style: TextStyle(color: AppColors.inkSoft)),
                  )
                : Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 640),
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(40, 20, 40, 40),
                        children: [
                          for (final note in trashed)
                            Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
                              decoration: BoxDecoration(
                                border: Border.all(color: AppColors.line),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(note.displayTitle,
                                            style: const TextStyle(
                                                fontSize: 14,
                                                color: AppColors.ink)),
                                        const SizedBox(height: 2),
                                        Text(
                                          note.deletedAt == null
                                              ? ''
                                              : 'Deleted ${fmt.format(note.deletedAt!)}',
                                          style: const TextStyle(
                                              fontSize: 11,
                                              color: AppColors.inkFaint),
                                        ),
                                      ],
                                    ),
                                  ),
                                  TextButton(
                                    onPressed: () => store.restoreNote(note),
                                    child: const Text('Restore'),
                                  ),
                                  IconButton(
                                    tooltip: 'Delete forever',
                                    icon: const Icon(Icons.delete_forever,
                                        size: 18),
                                    onPressed: () async {
                                      final ok = await _confirm(
                                          context,
                                          'Delete forever?',
                                          'This can\'t be undone.');
                                      if (ok) store.deleteNoteForever(note);
                                    },
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

Future<bool> _confirm(BuildContext context, String title, String body) async {
  final res = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: AppColors.surface,
      title: Text(title, style: const TextStyle(fontSize: 17)),
      content: Text(body, style: const TextStyle(fontSize: 14)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: const Color(0xFFB3261E)),
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Delete'),
        ),
      ],
    ),
  );
  return res ?? false;
}
