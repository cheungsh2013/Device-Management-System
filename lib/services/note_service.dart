import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';
import '../models/note.dart';

class NoteService {
  static const _uuid = Uuid();
  static const _fileName = 'notes.json';

  static Future<String> get _localPath async {
    final directory = await getApplicationDocumentsDirectory();
    return directory.path;
  }

  static Future<File> get _localFile async {
    final path = await _localPath;
    return File('$path/$_fileName');
  }

  static Future<List<Note>> getNotes() async {
    try {
      final file = await _localFile;
      if (!await file.exists()) {
        return [];
      }

      final contents = await file.readAsString();
      if (contents.isEmpty) {
        return [];
      }

      final List<dynamic> jsonList = json.decode(contents);
      return jsonList.map((json) => Note.fromJson(json)).toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    } catch (e) {
      print('讀取筆記錯誤: $e');
      return [];
    }
  }

  static Future<void> saveNote(String content, String? imagePath) async {
    try {
      final notes = await getNotes();
      final note = Note(
        id: _uuid.v4(),
        content: content,
        createdAt: DateTime.now(),
        imagePath: imagePath,
      );
      notes.add(note);

      final file = await _localFile;
      final jsonList = notes.map((note) => note.toJson()).toList();
      await file.writeAsString(json.encode(jsonList));
    } catch (e) {
      print('儲存筆記錯誤: $e');
      rethrow;
    }
  }

  static Future<void> deleteNote(String id) async {
    try {
      final notes = await getNotes();
      final noteToDelete = notes.firstWhere(
        (note) => note.id == id,
        orElse: () => throw Exception('找不到指定的筆記'),
      );

      // 先刪除圖片文件（如果有的話）
      if (noteToDelete.imagePath != null) {
        final imageFile = File(noteToDelete.imagePath!);
        if (await imageFile.exists()) {
          try {
            await imageFile.delete();
          } catch (e) {
            print('刪除圖片錯誤: $e');
            // 繼續執行，即使圖片刪除失敗
          }
        }
      }

      // 從列表中移除筆記
      notes.removeWhere((note) => note.id == id);

      // 儲存更新後的筆記列表
      final file = await _localFile;
      if (notes.isEmpty) {
        // 如果沒有筆記了，寫入空陣列
        await file.writeAsString('[]');
      } else {
        final jsonList = notes.map((note) => note.toJson()).toList();
        await file.writeAsString(json.encode(jsonList));
      }
    } catch (e) {
      print('刪除筆記錯誤: $e');
      rethrow;
    }
  }

  static Future<void> updateNote(Note note) async {
    try {
      final notes = await getNotes();
      final index = notes.indexWhere((n) => n.id == note.id);
      if (index == -1) {
        throw Exception('找不到要更新的筆記');
      }

      notes[index] = note;
      final file = await _localFile;
      final jsonList = notes.map((note) => note.toJson()).toList();
      await file.writeAsString(json.encode(jsonList));
    } catch (e) {
      print('更新筆記錯誤: $e');
      rethrow;
    }
  }
} 