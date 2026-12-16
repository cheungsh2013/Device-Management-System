import 'package:flutter_test/flutter_test.dart';
import 'dart:io';

import 'package:device_management_new/models/note.dart';
import 'package:device_management_new/services/note_service.dart';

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

  test('legacy single imagePath loads into imagePaths', () {
    final note = Note.fromJson({
      'id': '3',
      'content': '有相',
      'createdAt': '2026-12-15T10:00:00.000',
      'imagePath': '/data/note_images/a.jpg',
    });
    expect(note.imagePaths, ['/data/note_images/a.jpg']);
    expect(note.imagePath, '/data/note_images/a.jpg');
  });

  test('multiple imagePaths round-trip and dedupe legacy', () {
    final note = Note(
      id: '4',
      content: '多圖',
      createdAt: DateTime(2026, 12, 16),
      imagePaths: const ['/x/1.jpg', '/x/2.png'],
    );
    final restored = Note.fromJson(note.toJson());
    expect(restored.imagePaths, ['/x/1.jpg', '/x/2.png']);
    expect(restored.imagePath, '/x/1.jpg');
    final merged = Note.fromJson({
      'id': '5',
      'content': '',
      'createdAt': '2026-12-16T00:00:00.000',
      'imagePaths': ['/x/1.jpg'],
      'imagePath': '/x/1.jpg',
    });
    expect(merged.imagePaths, ['/x/1.jpg']);
  });

  test('copyImageFile copies into storage dir with unique name', () async {
    final tmp = await Directory.systemTemp.createTemp('note_img_test');
    addTearDown(() => tmp.delete(recursive: true));
    final source = File('${tmp.path}/photo.jpg');
    await source.writeAsBytes([1, 2, 3]);
    final targetDir = Directory('${tmp.path}/note_images');
    final copy = await NoteService.copyImageFile(source, targetDir);
    expect(await copy.exists(), isTrue);
    expect(copy.path, contains('/note_images/note_'));
    expect(copy.path, endsWith('.jpg'));
    expect(await copy.readAsBytes(), [1, 2, 3]);
    expect(await source.exists(), isTrue);
  });
}
