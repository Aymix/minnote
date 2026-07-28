// Basic smoke test for MinNote models.

import 'package:flutter_test/flutter_test.dart';
import 'package:minnote/models.dart';

void main() {
  test('Note round-trips through JSON', () {
    final now = DateTime.now();
    final note = Note(
      id: 'n1',
      title: 'Hello',
      createdAt: now,
      updatedAt: now,
      blocks: [
        Block(id: 'b1', type: BlockType.heading1, text: 'Title'),
        Block(id: 'b2', type: BlockType.todo, text: 'do it', checked: true),
      ],
    );

    final restored = Note.fromJson(note.toJson());

    expect(restored.title, 'Hello');
    expect(restored.blocks.length, 2);
    expect(restored.blocks[0].type, BlockType.heading1);
    expect(restored.blocks[1].checked, true);
  });

  test('displayTitle falls back to Untitled', () {
    final now = DateTime.now();
    final note = Note(id: 'n', createdAt: now, updatedAt: now);
    expect(note.displayTitle, 'Untitled');
  });
}
