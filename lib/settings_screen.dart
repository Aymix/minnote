import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'models.dart';
import 'store.dart';
import 'theme.dart';

/// Settings: toggle which block types are available in the editor's floating
/// toolbar. Paragraph is always on and cannot be disabled.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.onClose});
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    return Container(
      color: AppColors.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _TopBar(title: 'Settings', onClose: onClose),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(40, 28, 40, 40),
                  children: [
                    const Text('Blocks',
                        style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: AppColors.ink)),
                    const SizedBox(height: 4),
                    const Text(
                      'Choose which block types appear in the editor toolbar.',
                      style: TextStyle(fontSize: 13, color: AppColors.inkSoft),
                    ),
                    const SizedBox(height: 16),
                    for (final type in BlockType.values)
                      _blockToggle(store, type),
                    const SizedBox(height: 28),
                    const Text('About',
                        style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: AppColors.ink)),
                    const SizedBox(height: 8),
                    const Text(
                      'MinNote — a minimalistic, local-first notes app. '
                      'All your notes are stored only on this device.',
                      style: TextStyle(
                          fontSize: 13, color: AppColors.inkSoft, height: 1.5),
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

  Widget _blockToggle(AppStore store, BlockType type) {
    final always = type == BlockType.paragraph;
    final enabled = store.isBlockTypeEnabled(type);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.line),
        ),
        child: Row(
          children: [
            Icon(type.icon, size: 18, color: AppColors.inkSoft),
            const SizedBox(width: 12),
            Text(type.label,
                style: const TextStyle(fontSize: 14, color: AppColors.ink)),
            if (always) ...[
              const SizedBox(width: 8),
              const Text('always on',
                  style: TextStyle(fontSize: 11, color: AppColors.inkFaint)),
            ],
            const Spacer(),
            Switch(
              value: enabled,
              activeThumbColor: AppColors.accent,
              onChanged:
                  always ? null : (v) => store.setBlockTypeEnabled(type, v),
            ),
          ],
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.title, required this.onClose});
  final String title;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Container(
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
          Text(title,
              style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: AppColors.ink)),
        ],
      ),
    );
  }
}
