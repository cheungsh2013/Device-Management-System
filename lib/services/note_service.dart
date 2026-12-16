import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';
import '../models/note.dart';

/// Notes are stored as JSON in the documents directory.
///
/// Durability rules:
/// - Writes are atomic: write `notes.json.tmp`, flush, rename over
///   `notes.json`, then refresh `notes.json.bak` the same way. A crash
///   mid-write can never leave a half-written main file.
/// - Reads fall back to the `.bak` copy when the main file is corrupt,
///   and restore the main file from it.
/// - If neither copy can be parsed, reads throw instead of returning an
///   empty list — otherwise the next save/delete would silently overwrite
///   the (possibly recoverable) corrupt file with `[]`/one note and wipe
///   every note. The corrupt file is left untouched for manual recovery.
class NoteService {
  static const _uuid = Uuid();
  static const _fileName = 'notes.json';

  /// Serialises mutations so concurrent save/delete/update calls cannot
  /// interleave their read-modify-write cycles and lose each other's notes.
  static Future<void> _writeChain = Future<void>.value();

  static Future<T> _synchronized<T>(Future<T> Function() action) {
    final result = _writeChain.then((_) => action());
    // Keep the chain alive even when an action throws.
    _writeChain = result.then<void>((_) {}, onError: (_) {});
    return result;
  }

  static Future<String> get _localPath async {
    final directory = await getApplicationDocumentsDirectory();
    return directory.path;
  }

  static Future<File> get _localFile async {
    final path = await _localPath;
    return File('$path/$_fileName');
  }

  static Future<File> get _backupFile async {
    final path = await _localPath;
    return File('$path/$_fileName.bak');
  }

  /// Parses [file]; throws [FormatException] on any corrupt content.
  static Future<List<Note>> _readNotesFrom(File file) async {
    final contents = await file.readAsString();
    if (contents.trim().isEmpty) {
      throw const FormatException('筆記檔案為空');
    }
    final decoded = json.decode(contents);
    if (decoded is! List) {
      throw const FormatException('筆記檔案格式錯誤');
    }
    final notes = decoded.map((entry) {
      if (entry is! Map<String, dynamic>) {
        throw const FormatException('筆記記錄格式錯誤');
      }
      return Note.fromJson(entry);
    }).toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return notes;
  }

  static Future<List<Note>> _loadNotes() async {
    final file = await _localFile;
    final backup = await _backupFile;
    final mainExists = await file.exists();
    final backupExists = await backup.exists();

    if (!mainExists && !backupExists) {
      return []; // First run: no notes yet.
    }

    Object? mainError;
    if (mainExists) {
      try {
        return await _readNotesFrom(file);
      } catch (e) {
        mainError = e;
      }
    }

    // Main file missing or corrupt: fall back to the backup.
    if (backupExists) {
      try {
        final notes = await _readNotesFrom(backup);
        // Best-effort: restore the main file from the good backup so the
        // next read/write starts from a healthy file. Failure here must
        // not lose the recovered notes, so ignore errors.
        try {
          await _writeNotesAtomically(notes, updateBackup: false);
        } catch (_) {}
        return notes;
      } catch (_) {
        // Backup is corrupt too; fall through to the throw below.
      }
    }

    // An empty/truncated main file with no usable backup holds no
    // recoverable data, so starting fresh loses nothing.
    if (mainExists && await file.length() == 0) {
      return [];
    }

    // Never pretend there are no notes: callers would overwrite the file
    // and permanently wipe whatever is still in it.
    throw Exception('筆記檔案損壞，無法讀取（原檔案已保留）：$mainError');
  }

  static Future<List<Note>> getNotes() => _loadNotes();

  /// Directory (inside app documents) holding note image copies.
  static Future<Directory> get _noteImagesDir async {
    final dir = Directory('${await _localPath}/note_images');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  /// Copies [source] into [targetDir] under a unique name and returns the
  /// copy. The original (gallery/camera temp file) is left untouched.
  static Future<File> copyImageFile(File source, Directory targetDir) async {
    if (!await targetDir.exists()) {
      await targetDir.create(recursive: true);
    }
    final name = source.path.split(Platform.pathSeparator).last;
    final dot = name.lastIndexOf('.');
    final ext = dot > 0 ? name.substring(dot) : '.jpg';
    final target = File(
      '${targetDir.path}/note_${DateTime.now().microsecondsSinceEpoch}_${_uuid.v4()}$ext',
    );
    return source.copy(target.path);
  }

  /// Copies a picked image into app storage so it survives gallery
  /// changes; returns the stored path to persist with the note.
  static Future<String> importImage(String sourcePath) async {
    final dir = await _noteImagesDir;
    final copy = await copyImageFile(File(sourcePath), dir);
    return copy.path;
  }

  /// Writes [bytes] as a PNG into [targetDir] under a unique name.
  static Future<File> writeImageBytes(
    Uint8List bytes,
    Directory targetDir, {
    String prefix = 'drawing',
  }) async {
    if (!await targetDir.exists()) {
      await targetDir.create(recursive: true);
    }
    final target = File(
      '${targetDir.path}/${prefix}_${DateTime.now().microsecondsSinceEpoch}_${_uuid.v4()}.png',
    );
    await target.writeAsBytes(bytes, flush: true);
    return target;
  }

  /// Stores a hand-drawn PNG in the same note image storage as photos,
  /// so viewing, removal and note-deletion cleanup work identically.
  static Future<String> saveDrawingImage(Uint8List pngBytes) async {
    final dir = await _noteImagesDir;
    final file = await writeImageBytes(pngBytes, dir);
    return file.path;
  }

  /// Deletes an image file we copied into note storage. Files outside
  /// `note_images/` (e.g. legacy OCR paths) are only deleted when
  /// [force] is set (whole-note deletion, as before).
  static Future<void> deleteImageFile(String path, {bool force = false}) async {
    if (!force && !path.contains('/note_images/')) return;
    try {
      final file = File(path);
      if (await file.exists()) await file.delete();
    } catch (e) {
      print('刪除筆記圖片錯誤: $e');
    }
  }

  /// Atomic write: temp file + flush + rename, then refresh the backup.
  static Future<void> _writeNotesAtomically(
    List<Note> notes, {
    bool updateBackup = true,
  }) async {
    final file = await _localFile;
    final contents = json.encode(notes.map((note) => note.toJson()).toList());

    final tempFile = File('${file.path}.tmp');
    await tempFile.writeAsString(contents, flush: true);
    await tempFile.rename(file.path);

    if (updateBackup) {
      // Refresh .bak to the just-written good copy, also atomically.
      // Best-effort: the main file is already safely written.
      try {
        final backup = await _backupFile;
        final backupTemp = File('${backup.path}.tmp');
        await backupTemp.writeAsString(contents, flush: true);
        await backupTemp.rename(backup.path);
      } catch (e) {
        print('更新筆記備份錯誤: $e');
      }
    }
  }

  static Future<void> saveNote(
    String content,
    String? imagePath, {
    String title = '',
    List<String> imagePaths = const [],
  }) {
    return _synchronized(() async {
      // Throws if the existing file is unrecoverably corrupt, rather than
      // overwriting all existing notes with just this one.
      final notes = await _loadNotes();
      final now = DateTime.now();
      notes.add(Note(
        id: _uuid.v4(),
        title: title,
        content: content,
        createdAt: now,
        updatedAt: now,
        imagePaths: imagePaths,
        imagePath: imagePath,
      ));
      await _writeNotesAtomically(notes);
    });
  }

  static Future<void> deleteNote(String id) {
    return _synchronized(() async {
      final notes = await _loadNotes();
      final noteToDelete = notes.firstWhere(
        (note) => note.id == id,
        orElse: () => throw Exception('找不到指定的筆記'),
      );

      // 先刪除所有圖片文件，唔留孤兒檔案。
      for (final path in noteToDelete.imagePaths) {
        await deleteImageFile(path, force: true);
      }

      notes.removeWhere((note) => note.id == id);
      // Even when empty this writes '[]' through the atomic path; it is
      // only reached after a successful load, never after a read failure.
      await _writeNotesAtomically(notes);
    });
  }

  static Future<void> updateNote(Note note) {
    return _synchronized(() async {
      final notes = await _loadNotes();
      final index = notes.indexWhere((n) => n.id == note.id);
      if (index == -1) {
        throw Exception('找不到要更新的筆記');
      }
      final removedImages = notes[index]
          .imagePaths
          .where((path) => !note.imagePaths.contains(path))
          .toList();
      notes[index] = note;
      await _writeNotesAtomically(notes);
      // Images removed from the note: clean up our stored copies.
      for (final path in removedImages) {
        await deleteImageFile(path);
      }
    });
  }
}
