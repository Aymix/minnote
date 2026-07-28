import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'command_palette.dart';
import 'editor.dart';
import 'settings_screen.dart';
import 'sidebar.dart';
import 'store.dart';
import 'theme.dart';
import 'trash_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = await AppStore.load();
  runApp(
    ChangeNotifierProvider.value(
      value: store,
      child: const MinNoteApp(),
    ),
  );
}

class MinNoteApp extends StatelessWidget {
  const MinNoteApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MinNote',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      home: const HomeShell(),
    );
  }
}

enum _View { editor, settings, trash }

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  _View _view = _View.editor;

  void _openPalette() {
    showCommandPalette(
      context,
      onOpenSettings: () => setState(() => _view = _View.settings),
      onOpenTrash: () => setState(() => _view = _View.trash),
      onSelectNote: () => setState(() => _view = _View.editor),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();

    return Shortcuts(
      shortcuts: <ShortcutActivator, Intent>{
        const SingleActivator(LogicalKeyboardKey.keyK, control: true):
            const _PaletteIntent(),
        const SingleActivator(LogicalKeyboardKey.keyK, meta: true):
            const _PaletteIntent(),
        const SingleActivator(LogicalKeyboardKey.keyN, control: true):
            const _NewNoteIntent(),
        const SingleActivator(LogicalKeyboardKey.keyN, meta: true):
            const _NewNoteIntent(),
      },
      child: Actions(
        actions: <Type, Action<Intent>>{
          _PaletteIntent: CallbackAction<_PaletteIntent>(
              onInvoke: (_) => _openPalette()),
          _NewNoteIntent: CallbackAction<_NewNoteIntent>(onInvoke: (_) {
            store.createNote();
            setState(() => _view = _View.editor);
            return null;
          }),
        },
        child: Focus(
          autofocus: true,
          child: Scaffold(
            body: Row(
              children: [
                Sidebar(
                  onOpenSettings: () => setState(() => _view = _View.settings),
                  onOpenTrash: () => setState(() => _view = _View.trash),
                ),
                Expanded(child: _buildMain(store)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMain(AppStore store) {
    switch (_view) {
      case _View.settings:
        return SettingsScreen(onClose: () => setState(() => _view = _View.editor));
      case _View.trash:
        return TrashScreen(onClose: () => setState(() => _view = _View.editor));
      case _View.editor:
        final note = store.selectedNote;
        if (note == null) return const _EmptyState();
        return NoteEditor(key: ValueKey(note.id), note: note);
    }
  }
}

class _PaletteIntent extends Intent {
  const _PaletteIntent();
}

class _NewNoteIntent extends Intent {
  const _NewNoteIntent();
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    final store = context.read<AppStore>();
    return Container(
      color: AppColors.surface,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.description_outlined,
                size: 40, color: AppColors.inkFaint),
            const SizedBox(height: 12),
            const Text('No note selected',
                style: TextStyle(color: AppColors.inkSoft, fontSize: 15)),
            const SizedBox(height: 16),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: AppColors.accent),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('New note'),
              onPressed: () => store.createNote(),
            ),
          ],
        ),
      ),
    );
  }
}
