import 'package:flutter_test/flutter_test.dart';
import 'package:device_management_new/models/note.dart';

void main() {
  test('old note JSON without title/updatedAt still loads', () {
    final note = Note.fromJson({
      'id': '1',
      'content': '舊筆記',
      'createdAt': '2026-12-15T10:00:00.000',
      'imagePath': null,
    });
    expect(note.title, '');
    expect(note.content, '舊筆記');
    expect(note.updatedAt, note.createdAt);
  });

  test('title and updatedAt round-trip', () {
    final note = Note(
      id: '2',
      title: '舖頭跟進',
      content: '內容',
      createdAt: DateTime(2026, 12, 15, 10),
      updatedAt: DateTime(2026, 12, 15, 12),
    );
    final restored = Note.fromJson(note.toJson());
    expect(restored.title, '舖頭跟進');
    expect(restored.updatedAt, DateTime(2026, 12, 15, 12));
  });
}
