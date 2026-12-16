import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import '../models/note.dart';
import '../services/note_service.dart';
import '../widgets/note_drawing_page.dart';

class NotesScreen extends StatefulWidget {
  const NotesScreen({super.key});

  @override
  State<NotesScreen> createState() => _NotesScreenState();
}

class _NotesScreenState extends State<NotesScreen> {
  List<Note> _notes = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadNotes();
  }

  Future<void> _loadNotes() async {
    try {
      final notes = await NoteService.getNotes();
      if (mounted) {
        setState(() {
          _notes = notes;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('載入筆記失敗：$e')),
        );
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _deleteNote(String id) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('確認刪除'),
        content: const Text('確定要刪除這個筆記嗎？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('刪除'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      await NoteService.deleteNote(id);
      await _loadNotes();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('筆記已刪除')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('刪除筆記失敗：$e')),
        );
      }
    }
  }

  Future<void> _showNoteDialog({Note? note}) async {
    final result = await Navigator.of(context)
        .push<({String title, String content, List<String> imagePaths})>(
      MaterialPageRoute(builder: (_) => _NoteEditorPage(note: note)),
    );
    if (result == null || !mounted) return;
    final title = result.title;
    final content = result.content;
    if (title.isEmpty && content.isEmpty && result.imagePaths.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('標題、內容同圖片唔可以全部空白')),
      );
      return;
    }
    try {
      if (note == null) {
        await NoteService.saveNote(content, null, title: title, imagePaths: result.imagePaths);
      } else {
        await NoteService.updateNote(Note(
          id: note.id,
          title: title,
          content: content,
          createdAt: note.createdAt,
          updatedAt: DateTime.now(),
          imagePaths: result.imagePaths,
        ));
      }
      await _loadNotes();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(note == null ? '筆記已新增' : '筆記已更新')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('儲存筆記失敗：$e')),
        );
      }
    }
  }

  void _viewImages(List<String> imagePaths, int initialIndex) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => _NoteImageViewer(
          imagePaths: imagePaths,
          initialIndex: initialIndex,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('我的筆記'),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showNoteDialog(),
        icon: const Icon(Icons.add),
        label: const Text('新增筆記'),
      ),
      body: _notes.isEmpty
          ? const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.note_alt_outlined,
                    size: 64,
                    color: Colors.grey,
                  ),
                  SizedBox(height: 16),
                  Text(
                    '還沒有筆記',
                    style: TextStyle(
                      fontSize: 18,
                      color: Colors.grey,
                    ),
                  ),
                  SizedBox(height: 8),
                  Text(
                    '撳右下角「＋ 新增筆記」寫低備忘',
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey,
                    ),
                  ),
                ],
              ),
            )
          : ListView.builder(
              itemCount: _notes.length,
              padding: const EdgeInsets.all(16),
              itemBuilder: (context, index) {
                final note = _notes[index];
                return Card(
                  margin: const EdgeInsets.only(bottom: 16),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => _showNoteDialog(note: note),
                    child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (note.imagePaths.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                          child: SizedBox(
                            height: 96,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: note.imagePaths.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(width: 8),
                              itemBuilder: (context, i) {
                                final path = note.imagePaths[i];
                                return GestureDetector(
                                  onTap: () =>
                                      _viewImages(note.imagePaths, i),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: Image.file(
                                      File(path),
                                      width: 96,
                                      height: 96,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, __, ___) => Container(
                                        width: 96,
                                        height: 96,
                                        color: Colors.grey[300],
                                        child: const Icon(
                                          Icons.broken_image_outlined,
                                          color: Colors.grey,
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (note.title.isNotEmpty) ...[
                              Text(
                                note.title,
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 6),
                            ],
                            if (note.content.isNotEmpty)
                              Text(
                                note.content,
                                style: const TextStyle(fontSize: 16),
                              ),
                            const SizedBox(height: 8),
                            Text(
                              DateFormat('yyyy/MM/dd HH:mm')
                                  .format(note.updatedAt),
                              style: TextStyle(
                                fontSize: 14,
                                color: Colors.grey[600],
                              ),
                            ),
                          ],
                        ),
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton.icon(
                            onPressed: () => _showNoteDialog(note: note),
                            icon: const Icon(Icons.edit),
                            label: const Text('編輯'),
                          ),
                          TextButton.icon(
                            onPressed: () => _deleteNote(note.id),
                            icon: const Icon(
                              Icons.delete,
                              color: Colors.red,
                            ),
                            label: const Text(
                              '刪除',
                              style: TextStyle(color: Colors.red),
                            ),
                          ),
                        ],
                      ),
                    ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}

/// 筆記全頁編輯器：標題、大內容區、圖片區、儲存掣。
/// controller 由自己 State 擁有並釋放，避免紅畫面問題。
class _NoteEditorPage extends StatefulWidget {
  final Note? note;
  const _NoteEditorPage({this.note});

  @override
  State<_NoteEditorPage> createState() => _NoteEditorPageState();
}

class _NoteEditorPageState extends State<_NoteEditorPage> {
  late final _titleController =
      TextEditingController(text: widget.note?.title ?? '');
  late final _contentController =
      TextEditingController(text: widget.note?.content ?? '');
  late final List<String> _imagePaths = [...?widget.note?.imagePaths];

  /// Images copied into storage during this dialog session; deleted
  /// again if the user cancels so no orphan files are left.
  final List<String> _newlyImported = [];
  bool _picking = false;

  Future<void> _addFromGallery() async {
    if (_picking) return;
    setState(() => _picking = true);
    try {
      final picked = await ImagePicker().pickMultiImage();
      for (final file in picked) {
        final stored = await NoteService.importImage(file.path);
        _newlyImported.add(stored);
        if (mounted) setState(() => _imagePaths.add(stored));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('加入圖片失敗：$e')),
        );
      }
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _addFromCamera() async {
    if (_picking) return;
    setState(() => _picking = true);
    try {
      final picked =
          await ImagePicker().pickImage(source: ImageSource.camera);
      if (picked != null) {
        final stored = await NoteService.importImage(picked.path);
        _newlyImported.add(stored);
        if (mounted) setState(() => _imagePaths.add(stored));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('影相失敗：$e')),
        );
      }
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _addDrawing() async {
    if (_picking) return;
    final bytes = await Navigator.of(context).push<Uint8List>(
      MaterialPageRoute(builder: (_) => const NoteDrawingPage()),
    );
    if (bytes == null || !mounted) return; // Cancelled: nothing stored.
    try {
      final stored = await NoteService.saveDrawingImage(bytes);
      _newlyImported.add(stored);
      if (mounted) setState(() => _imagePaths.add(stored));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('加入畫圖失敗：$e')),
        );
      }
    }
  }

  Future<void> _cancel() async {
    // Clean up copies made in this session; originals stay untouched.
    for (final path in _newlyImported) {
      await NoteService.deleteImageFile(path);
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _cancel();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.note == null ? '新增筆記' : '編輯筆記'),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: _cancel,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop((
                title: _titleController.text.trim(),
                content: _contentController.text.trim(),
                imagePaths: List<String>.of(_imagePaths),
              )),
              child: const Text('儲存'),
            ),
          ],
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _titleController,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    labelText: '標題（可留空）',
                    hintText: '例如：邊間舖頭要跟進',
                  ),
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: TextField(
                    controller: _contentController,
                    maxLines: null,
                    expands: true,
                    textAlignVertical: TextAlignVertical.top,
                    autofocus: widget.note == null,
                    style: const TextStyle(fontSize: 17),
                    decoration: const InputDecoration(
                      border: OutlineInputBorder(),
                      labelText: '內容',
                      hintText: '輸入筆記內容',
                      alignLabelWithHint: true,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                if (_imagePaths.isNotEmpty) ...[
                  SizedBox(
                    height: 88,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _imagePaths.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (context, i) => Stack(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.file(
                              File(_imagePaths[i]),
                              width: 88,
                              height: 88,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => Container(
                                width: 88,
                                height: 88,
                                color: Colors.grey[300],
                                child: const Icon(
                                  Icons.broken_image_outlined,
                                  color: Colors.grey,
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            top: 0,
                            right: 0,
                            child: GestureDetector(
                              onTap: () =>
                                  setState(() => _imagePaths.removeAt(i)),
                              child: Container(
                                decoration: const BoxDecoration(
                                  color: Colors.black54,
                                  shape: BoxShape.circle,
                                ),
                                padding: const EdgeInsets.all(2),
                                child: const Icon(
                                  Icons.close,
                                  size: 16,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _picking ? null : _addFromGallery,
                        icon: const Icon(Icons.photo_library_outlined),
                        label: const Text('相簿加圖'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _picking ? null : _addFromCamera,
                        icon: const Icon(Icons.camera_alt_outlined),
                        label: const Text('影相'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _picking ? null : _addDrawing,
                        icon: const Icon(Icons.draw_outlined),
                        label: const Text('手寫畫圖'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: () => Navigator.of(context).pop((
                    title: _titleController.text.trim(),
                    content: _contentController.text.trim(),
                    imagePaths: List<String>.of(_imagePaths),
                  )),
                  icon: const Icon(Icons.save),
                  label: const Text('儲存筆記'),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    textStyle: const TextStyle(fontSize: 17),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 全屏睇圖：左右滑切換同一筆記嘅圖片，可放大縮小。
class _NoteImageViewer extends StatefulWidget {
  final List<String> imagePaths;
  final int initialIndex;
  const _NoteImageViewer({required this.imagePaths, this.initialIndex = 0});

  @override
  State<_NoteImageViewer> createState() => _NoteImageViewerState();
}

class _NoteImageViewerState extends State<_NoteImageViewer> {
  late final _pageController =
      PageController(initialPage: widget.initialIndex);
  late int _index = widget.initialIndex;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text('查看圖片 ${_index + 1}/${widget.imagePaths.length}'),
      ),
      body: PageView.builder(
        controller: _pageController,
        itemCount: widget.imagePaths.length,
        onPageChanged: (i) => setState(() => _index = i),
        itemBuilder: (context, i) => Center(
          child: InteractiveViewer(
            minScale: 0.5,
            maxScale: 4.0,
            child: Image.file(
              File(widget.imagePaths[i]),
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => const Icon(
                Icons.broken_image_outlined,
                color: Colors.white54,
                size: 64,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
