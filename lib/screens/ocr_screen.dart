import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:share_plus/share_plus.dart';
import 'package:path_provider/path_provider.dart';
import '../services/permission_service.dart';
import '../services/note_service.dart';
import 'notes_screen.dart';

class OCRScreen extends StatefulWidget {
  const OCRScreen({super.key});

  @override
  State<OCRScreen> createState() => _OCRScreenState();
}

class _OCRScreenState extends State<OCRScreen> with WidgetsBindingObserver {
  File? _image;
  String _recognizedText = '';
  bool _isProcessing = false;
  final TextEditingController _textController = TextEditingController();
  final _textRecognizer = TextRecognizer(script: TextRecognitionScript.chinese);

  /// 未有權限而暫停嘅動作：用戶去設定授權後返嚟會自動繼續。
  ImageSource? _pendingSource;

  /// 防止 resume 重試同用戶連撳同時開兩個 picker。
  bool _isPicking = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _textRecognizer.close();
    _textController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    final pending = _pendingSource;
    if (pending == null || _isPicking) return;
    _pendingSource = null;
    // 由設定返嚟：重新檢查權限，有就自動繼續之前想做嘅動作。
    _resumePending(pending);
  }

  Future<void> _resumePending(ImageSource source) async {
    final granted = source == ImageSource.camera
        ? await PermissionService.hasCameraPermission()
        : await PermissionService.hasPhotosPermission();
    if (!mounted) return;
    if (granted) {
      await _getImage(source);
    } else {
      _showPermissionSnack(source);
    }
  }

  void _showPermissionSnack(ImageSource source) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
            source == ImageSource.camera ? '需要相機權限才能拍照' : '需要照片權限才能從相簿選擇圖片'),
        action: SnackBarAction(
          label: '去設定',
          onPressed: () {
            // 記低想做嘅動作，授權後返嚟自動繼續。
            _pendingSource = source;
            PermissionService.openSettings();
          },
        ),
      ),
    );
  }

  void _showTipsDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('拍攝小技巧'),
        content: const SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('1. 保持手機穩定，避免晃動'),
              Text('2. 確保光線充足'),
              Text('3. 文字要與背景形成對比'),
              Text('4. 避免文字傾斜或變形'),
              Text('5. 盡量使用白底黑字'),
              SizedBox(height: 16),
              Text('常用場景：'),
              Text('• 掃描紙本文件'),
              Text('• 識別名片'),
              Text('• 翻譯外文文字'),
              Text('• 擷取簡報內容'),
              Text('• 記錄白板筆記'),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('知道了'),
          ),
        ],
      ),
    );
  }

  Future<void> _shareText() async {
    if (_textController.text.isNotEmpty) {
      await Share.share(_textController.text, subject: '分享識別文字');
    }
  }

  Future<void> _saveAsNote() async {
    if (_textController.text.isEmpty) return;

    try {
      String? imagePath;
      if (_image != null) {
        final directory = await getApplicationDocumentsDirectory();
        final fileName = '${DateTime.now().millisecondsSinceEpoch}.jpg';
        final savedImage = await _image!.copy('${directory.path}/$fileName');
        imagePath = savedImage.path;
      }

      await NoteService.saveNote(_textController.text, imagePath);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('已儲存為筆記'),
            duration: Duration(seconds: 2),
          ),
        );

        // 導航到筆記列表頁面
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => const NotesScreen()),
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

  Future<void> _getImage(ImageSource source) async {
    if (_isPicking) return;
    _isPicking = true;
    try {
      // 拍照只需要相機權限，相簿只需要照片權限，唔好兩個都要齊。
      // 永久拒絕時 PermissionService 會等用戶去設定授權返嚟先回覆，
      // 所以呢度授權成功就會即刻繼續開相機/相簿。
      final hasPermission = source == ImageSource.camera
          ? await PermissionService.requestCameraPermission(context)
          : await PermissionService.requestPhotosPermission(context);
      if (!hasPermission) {
        _showPermissionSnack(source);
        return;
      }
      if (!mounted) return;

      final pickedFile = await ImagePicker().pickImage(
        source: source,
        imageQuality: 100,
      );

      if (pickedFile != null) {
        setState(() {
          _image = File(pickedFile.path);
          _recognizedText = '';
          _textController.clear();
          _isProcessing = true;
        });

        try {
          await _processImage();
        } catch (e) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('文字識別錯誤：$e')),
            );
          }
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('錯誤：$e')),
        );
      }
    } finally {
      _isPicking = false;
      if (mounted) {
        setState(() {
          _isProcessing = false;
        });
      }
    }
  }

  Future<void> _processImage() async {
    if (_image == null) return;

    try {
      final inputImage = InputImage.fromFile(_image!);
      final recognizedText = await _textRecognizer.processImage(inputImage);

      if (mounted) {
        setState(() {
          _recognizedText = recognizedText.text;
          _textController.text = _recognizedText;
          _isProcessing = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isProcessing = false;
        });
        rethrow;
      }
    }
  }

  void _copyToClipboard() {
    if (_textController.text.isNotEmpty) {
      Clipboard.setData(ClipboardData(text: _textController.text));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('文字已複製到剪貼簿')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('文字識別'),
        actions: [
          IconButton(
            icon: const Icon(Icons.help_outline),
            onPressed: _showTipsDialog,
            tooltip: '使用技巧',
          ),
          if (_textController.text.isNotEmpty) ...[
            IconButton(
              icon: const Icon(Icons.copy),
              onPressed: _copyToClipboard,
              tooltip: '複製文字',
            ),
            IconButton(
              icon: const Icon(Icons.share),
              onPressed: _shareText,
              tooltip: '分享文字',
            ),
            IconButton(
              icon: const Icon(Icons.note_add),
              onPressed: _saveAsNote,
              tooltip: '儲存筆記',
            ),
            IconButton(
              icon: const Icon(Icons.clear),
              onPressed: () {
                setState(() {
                  _textController.clear();
                });
              },
              tooltip: '清除文字',
            ),
          ],
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (!_isProcessing && _image == null)
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      children: [
                        const Icon(
                          Icons.camera_enhance,
                          size: 48,
                          color: Colors.blue,
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          '點擊下方按鈕開始識別文字',
                          style: TextStyle(fontSize: 18),
                        ),
                        TextButton(
                          onPressed: _showTipsDialog,
                          child: const Text('查看使用技巧'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            Expanded(
              child: SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_image != null) ...[
                        Stack(
                          children: [
                            Container(
                              constraints: const BoxConstraints(maxHeight: 300),
                              decoration: BoxDecoration(
                                border: Border.all(color: Colors.grey[300]!),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: Image.file(
                                  _image!,
                                  fit: BoxFit.contain,
                                  errorBuilder: (context, error, stackTrace) =>
                                      const SizedBox(
                                    height: 120,
                                    child: Center(
                                      child: Icon(
                                        Icons.broken_image_outlined,
                                        size: 48,
                                        color: Colors.grey,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            Positioned(
                              right: 0,
                              top: 0,
                              child: IconButton(
                                icon: const Icon(
                                  Icons.close,
                                  color: Colors.red,
                                ),
                                onPressed: () {
                                  setState(() {
                                    _image = null;
                                  });
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                      ],
                      if (_isProcessing)
                        const Center(
                          child: Padding(
                            padding: EdgeInsets.all(16.0),
                            child: Column(
                              children: [
                                CircularProgressIndicator(),
                                SizedBox(height: 8),
                                Text('正在識別文字...'),
                              ],
                            ),
                          ),
                        ),
                      if (!_isProcessing &&
                          (_image != null || _textController.text.isNotEmpty))
                        Container(
                          padding: const EdgeInsets.all(16.0),
                          decoration: BoxDecoration(
                            color: Colors.grey[200],
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: Colors.grey[400]!,
                              width: 1,
                            ),
                          ),
                          child: TextField(
                            controller: _textController,
                            maxLines: null,
                            decoration: const InputDecoration(
                              hintText: '識別結果將顯示在這裡\n你可以直接編輯文字',
                              border: InputBorder.none,
                              hintStyle: TextStyle(
                                fontSize: 18,
                                color: Colors.grey,
                              ),
                            ),
                            style: const TextStyle(
                              fontSize: 24,
                              height: 1.5,
                              letterSpacing: 1,
                            ),
                            textAlign: TextAlign.left,
                            textAlignVertical: TextAlignVertical.top,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.all(16.0),
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.1),
                    blurRadius: 4,
                    offset: const Offset(0, -2),
                  ),
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () => _getImage(ImageSource.camera),
                      icon: const Icon(Icons.camera_alt),
                      label: const Text('拍照'),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () => _getImage(ImageSource.gallery),
                      icon: const Icon(Icons.photo_library),
                      label: const Text('相簿'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
